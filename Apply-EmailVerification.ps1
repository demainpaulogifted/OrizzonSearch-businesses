# Apply-EmailVerification.ps1 - require a real emailed code before an account is active
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Set-Location $PSScriptRoot
$Utf8 = New-Object System.Text.UTF8Encoding($false)
function Save-Text([string]$Path, [string]$Text) { [System.IO.File]::WriteAllText($Path, $Text, $Utf8) }

Write-Host '=== 1/5  Supabase project + access token ===' -ForegroundColor Cyan
$ref = $null
if (Test-Path .env.local) {
  $line = Get-Content .env.local | Where-Object { $_ -match '^\s*NEXT_PUBLIC_SUPABASE_URL\s*=' } | Select-Object -First 1
  if ($line -and $line -match 'https://([a-z0-9-]+)\.supabase\.co') { $ref = $Matches[1] }
}
if (-not $ref) { $ref = Read-Host 'Project ref (the xxxx in https://xxxx.supabase.co)' }
Write-Host "Project: $ref"
Write-Host 'Create/copy a token at https://supabase.com/dashboard/account/tokens (starts with sbp_)'
$token = (Read-Host 'Paste Supabase access token').Trim()
$H = @{ Authorization = "Bearer $token" }
$api = "https://api.supabase.com/v1/projects/$ref/config/auth"

Write-Host '=== 2/5  Current auth config (diagnosis) ===' -ForegroundColor Cyan
try { $cfg = Invoke-RestMethod -Method Get -Uri $api -Headers $H }
catch { Write-Host $_.ErrorDetails.Message -ForegroundColor Red; throw 'API call failed - check the sbp_ token and project ref.' }
Write-Host ("  mailer_autoconfirm = {0}   <-- true means instant-confirm, NO email sent" -f $cfg.mailer_autoconfirm)
Write-Host ("  SMTP: {0}:{1} user={2} from={3}" -f $cfg.smtp_host, $cfg.smtp_port, $cfg.smtp_user, $cfg.smtp_admin_email)
Write-Host ("  Site URL: {0}" -f $cfg.site_url)

Write-Host '=== 3/5  Applying the fix ===' -ForegroundColor Cyan
$allow = @()
if ($cfg.uri_allow_list) { $allow += @($cfg.uri_allow_list -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
foreach ($u in @('https://orizzonsearch.com/**','http://localhost:3000/**','https://*.vercel.app/**')) {
  if ($allow -notcontains $u) { $allow += $u }
}
$template = @'
<h2>Confirm your email</h2>
<p>Your OrizzonSearch verification code:</p>
<h1 style="letter-spacing:6px">{{ .Token }}</h1>
<p>Enter this code on the verification page. It expires in 15 minutes.</p>
<p>Or confirm with one click: <a href="{{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }}&type=email&next=/account">Confirm my email</a></p>
<p>If you did not create an account, you can ignore this email.</p>
'@
$body = @{
  external_email_enabled = $true
  mailer_autoconfirm = $false
  mailer_otp_exp = 900
  mailer_otp_length = 6
  site_url = 'https://orizzonsearch.com'
  uri_allow_list = ($allow -join ',')
  mailer_subjects_confirmation = 'Your OrizzonSearch verification code'
  mailer_templates_confirmation_content = $template
  rate_limit_email_sent = 100
}
if (-not $cfg.smtp_host) {
  Write-Host 'No custom SMTP found - configuring Resend now.' -ForegroundColor Yellow
  $body.smtp_host = 'smtp.resend.com'; $body.smtp_port = '465'; $body.smtp_user = 'resend'
  $body.smtp_pass = (Read-Host 'Resend API key (re_...)').Trim()
  $body.smtp_admin_email = (Read-Host 'Sender email on your VERIFIED Resend domain (e.g. no-reply@orizzonsearch.com)').Trim()
  $body.smtp_sender_name = 'OrizzonSearch'
} else { Write-Host 'Keeping your existing Resend SMTP settings.' }
try { Invoke-RestMethod -Method Patch -Uri $api -Headers $H -ContentType 'application/json' -Body ($body | ConvertTo-Json -Depth 6) | Out-Null }
catch { Write-Host $_.ErrorDetails.Message -ForegroundColor Red; throw 'PATCH failed.' }
$check = Invoke-RestMethod -Method Get -Uri $api -Headers $H
if ($check.mailer_autoconfirm) { throw 'Still autoconfirming - enable "Confirm email" manually in Authentication > Sign In / Up.' }
Write-Host '  Confirm email is ON. New signups must enter the emailed 6-digit code.' -ForegroundColor Green

Write-Host '=== 4/5  Hardening app code ===' -ForegroundColor Cyan
$p = Join-Path $PSScriptRoot 'src/app/auth/confirm/route.ts'
$c = [System.IO.File]::ReadAllText($p)
if ($c -notmatch 'exchangeCodeForSession') {
  $nl = "`n"; if ($c.Contains("`r`n")) { $nl = "`r`n" }
  $block = @(
    '  const code = url.searchParams.get("code");',
    '  if (code) {',
    '    const supabase = await createClient();',
    '    const { error } = await supabase.auth.exchangeCodeForSession(code);',
    '    if (!error) return NextResponse.redirect(new URL(next, url.origin));',
    '  }', ''
  ) -join $nl
  $anchor = '  if (token_hash && type) {'
  if (-not $c.Contains($anchor)) { throw "Anchor not found in $p" }
  Save-Text $p ($c.Replace($anchor, $block + $nl + $anchor))
  Write-Host '  patched src/app/auth/confirm/route.ts'
} else { Write-Host '  confirm route already patched' }
$p2 = Join-Path $PSScriptRoot 'src/lib/auth/actions.ts'
$a = [System.IO.File]::ReadAllText($p2)
$old = '  if (data.session) redirect(safeNextPath(formData.get("next")));'
if ($a.Contains($old)) {
  $nl2 = "`n"; if ($a.Contains("`r`n")) { $nl2 = "`r`n" }
  $new = @(
    '  if (data.session && data.user?.email_confirmed_at) redirect(safeNextPath(formData.get("next")));',
    '  if (data.session) await supabase.auth.signOut();'
  ) -join $nl2
  Save-Text $p2 ($a.Replace($old, $new))
  Write-Host '  patched src/lib/auth/actions.ts'
} else { Write-Host '  actions.ts already patched' }

Write-Host '=== 5/5  Commit + push (Vercel auto-deploys) ===' -ForegroundColor Cyan
git add Apply-EmailVerification.ps1 src/app/auth/confirm/route.ts src/lib/auth/actions.ts
$staged = git diff --cached --name-only
if ($staged) {
  git commit -m "fix(auth): enforce email verification - disable autoconfirm, OTP email template, harden confirm route"
  git push
} else { Write-Host 'Nothing new to commit.' }
Write-Host ''
Write-Host 'DONE. Wait ~2 min for Vercel, then sign up with a BRAND-NEW email: you must land on /verify-email and get a 6-digit code.' -ForegroundColor Green
Write-Host 'Note: accounts created while autoconfirm was ON stay confirmed - delete test users in Supabase > Authentication > Users.'