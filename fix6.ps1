$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
# revert the biz page that got merged/broken, back to working original
git checkout -- "src/app/(public)/biz/[slug]/page.tsx"
Write-Host 'reverted biz page to original'
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Lit($path, $old, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  if (-not $c.Contains($old)) { throw "Pattern not found in $path" }
  [IO.File]::WriteAllText($p, $c.Replace($old, $new), $utf8); Write-Host "patched $path"
}
function Splice($path, $pattern, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  $m = [regex]::Match($c, $pattern)
  if (-not $m.Success) { throw "Regex not found in $path" }
  $c = $c.Substring(0, $m.Index) + $new + $c.Substring($m.Index + $m.Length)
  [IO.File]::WriteAllText($p, $c, $utf8); Write-Host "patched $path"
}
# Only the Share-button crash fix on the clean original file
Lit 'src/app/(public)/biz/[slug]/page.tsx' 'import { Badge, ButtonLink, Card, Stars } from "@/components/ui";' @'
import { Badge, ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { ShareButton } from "./share-button";
'@
Lit 'src/app/(public)/biz/[slug]/page.tsx' @'
                <button onClick={() => navigator.clipboard?.writeText(siteUrl(`/biz/${b.slug}`))} className={buttonClasses("outline", "sm")}>
                  <Share2 className="size-4" /> Share
                </button>
'@ '                <ShareButton slug={b.slug} />'
Lit 'src/app/(public)/biz/[slug]/page.tsx' '  Phone, Share2, Star, UserPlus,' '  Phone, Star, UserPlus,'
Splice 'src/app/(public)/biz/[slug]/page.tsx' '\r?\nfunction buttonClasses\(variant: "primary" \| "outline", size: "sm", className\?: string\) \{[\s\S]*?\r?\n\}' ''

Write-Host 'Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed - paste the errors above.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed - paste the errors above.' }
git add -A
git commit -m 'Fix submission wizard, admin allowlist auth, draft restore, share crash, search'
git push -u origin fix/production-functionality
Write-Host 'DONE - pushed branch fix/production-functionality.'