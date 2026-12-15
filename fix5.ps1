$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
# revert the admin review page to its working original (the enhancement wasn't required)
git checkout -- "src/app/(admin)/admin/businesses/page.tsx"
Write-Host 'reverted admin businesses page to original'
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Soft($path, $old, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  if (-not $c.Contains($old)) { Write-Host "skipped (not present) $path"; return }
  [IO.File]::WriteAllText($p, $c.Replace($old, $new), $utf8); Write-Host "patched $path"
}
# migration 18 apostrophe fix (only matters for fresh installs; safe to skip)
Soft 'supabase/migrations/20261215000018_paid_business_submissions.sql' "('CI','Cote d'Ivoire','XOF','+225')," "('CI','Cote d''Ivoire','XOF','+225'),"

Write-Host 'Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed - paste the errors above.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed - paste the errors above.' }
git add -A
git commit -m 'Fix submission wizard, admin allowlist auth, draft restore, preview, search'
git push -u origin fix/production-functionality
Write-Host 'DONE - pushed branch fix/production-functionality.'