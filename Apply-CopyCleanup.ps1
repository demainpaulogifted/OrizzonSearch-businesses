# Apply-CopyCleanup.ps1 - remove development-phase wording from the live UI
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$Utf8 = New-Object System.Text.UTF8Encoding($false)
function Save-Text([string]$Path, [string]$Text) { [System.IO.File]::WriteAllText((Resolve-Path $Path), $Text, $Utf8) }

Write-Host '=== 1/5  Account page: keep only the business-owner sentence ===' -ForegroundColor Cyan
$p = 'src/app/(account)/account/page.tsx'
$c = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot $p))
$pattern = 'Business-owner tools unlock when you submit your first business \(Phase 2\)\. Administrators\s+see an extra Admin entry in the desktop navigation\.'
if ($c -match $pattern) {
  Save-Text $p ([regex]::Replace($c, $pattern, 'Business-owner tools unlock when you submit your first business.'))
  Write-Host '  fixed'
} else { Write-Host '  already clean' }

Write-Host '=== 2/5  Professional Coming soon card (Saved / Reviews / Following / Settings) ===' -ForegroundColor Cyan
$p = 'src/components/phase-placeholder.tsx'
$c = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot $p))
if ($c -match 'Scheduled for Phase') {
  $new = @'
import { ArrowLeft, Clock } from "lucide-react";
import { Badge, ButtonLink, Card } from "@/components/ui";

export function PhasePlaceholder({ title, description }: { title: string; phase?: number; description: string }) {
  return (
    <div className="mx-auto max-w-3xl px-4 py-10 lg:px-6">
      <Card className="p-6 md:p-10">
        <Badge tone="accent">
          <Clock className="size-3" /> Coming soon
        </Badge>
        <h1 className="mt-3 text-2xl font-extrabold text-navy-900">{title}</h1>
        <p className="mt-2 text-sm leading-6 text-navy-600">{description}</p>
        <p className="mt-4 rounded-lg bg-soft p-3 text-xs text-navy-600">
          We are putting the finishing touches on this page. It will be available soon.
        </p>
        <div className="mt-6 flex flex-wrap gap-2">
          <ButtonLink href="/" variant="outline" size="sm">
            <ArrowLeft className="size-4" /> Back to discovery
          </ButtonLink>
          <ButtonLink href="/dashboard" size="sm">Business workspace</ButtonLink>
        </div>
      </Card>
    </div>
  );
}
'@
  Save-Text $p $new
  Write-Host '  rewrote the placeholder card (no Phase numbers, no internal architecture notes)'
} else { Write-Host '  already clean' }

Write-Host '=== 3/5  Bell menu + reviews description ===' -ForegroundColor Cyan
$p = 'src/components/layout/header-client.tsx'
$c = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot $p))
$old = 'Account, listing and payment notifications arrive here in later phases.'
if ($c.Contains($old)) {
  Save-Text $p ($c.Replace($old, 'Account, listing and payment notifications will appear here.'))
  Write-Host '  fixed bell menu'
} else { Write-Host '  bell menu already clean' }
$p = 'src/app/(account)/reviews/page.tsx'
$c = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot $p))
$old = 'Reviews you have written, with edit and moderation status.'
if ($c.Contains($old)) {
  Save-Text $p ($c.Replace($old, 'Reviews you have written for businesses.'))
  Write-Host '  fixed reviews description'
} else { Write-Host '  reviews description already clean' }

Write-Host '=== 4/5  Full src scan for leftover development wording ===' -ForegroundColor Cyan
$hits = Get-ChildItem -Path src -Recurse -Include *.ts,*.tsx |
  Select-String -Pattern 'Phase\s*\d','later phases','Scheduled for Phase','under development','not implemented','TODO','FIXME','lorem ipsum','scaffold','one app, one database','Admin entry' |
  Where-Object { $_.Line -notmatch '^\s*(//|\*|/\*)' }
if ($hits) {
  Write-Host '  Remaining matches to review (code comments are fine, user-visible text is not):' -ForegroundColor Yellow
  $hits | ForEach-Object { Write-Host ("  {0}:{1}: {2}" -f $_.Path.Replace($PSScriptRoot + '\', ''), $_.LineNumber, $_.Line.Trim()) }
} else { Write-Host '  No development wording left in src.' -ForegroundColor Green }

Write-Host '=== 5/5  Commit + push (Vercel auto-deploys) ===' -ForegroundColor Cyan
git add Apply-CopyCleanup.ps1 'src/app/(account)/account/page.tsx' 'src/components/phase-placeholder.tsx' 'src/components/layout/header-client.tsx' 'src/app/(account)/reviews/page.tsx'
$staged = git diff --cached --name-only
if ($staged) {
  git commit -m "chore(copy): remove development-phase wording from live UI"
  git push
} else { Write-Host 'Nothing new to commit.' }
Write-Host 'DONE. After Vercel deploys, check /account, /saved, /reviews, /following, /dashboard/settings and the bell menu.' -ForegroundColor Green