# Apply-Fix-Build.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }
function Write-Utf8([string]$p, [string]$c) {
  [System.IO.File]::WriteAllText($p, $c, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  fixed $p" -ForegroundColor Green
}

# --- 1) claim action: make fail() a declared never-returning fn so TS narrows ---
$p1 = "src/app/(public)/claim/[slug]/actions.ts"
$c1 = [System.IO.File]::ReadAllText($p1)
$old1 = 'const fail = (msg: string) => redirect('
$new1 = 'const fail: (msg: string) => never = (msg: string) => redirect('
if ($c1.Contains($old1)) { Write-Utf8 $p1 $c1.Replace($old1, $new1) }
elseif ($c1.Contains($new1)) { Write-Host "  claim actions already fixed" -ForegroundColor Yellow }
else { throw "fail() helper not found in claim actions." }

# --- 2) admin claims action: null-guard user ---
$p2 = "src/app/(admin)/admin/claims/actions.ts"
$c2 = [System.IO.File]::ReadAllText($p2)
$old2 = 'if (!(await getIsAdmin(user))) throw new Error("Forbidden");'
$new2 = 'if (!user || !(await getIsAdmin(user))) throw new Error("Forbidden");'
if ($c2.Contains($old2)) { Write-Utf8 $p2 $c2.Replace($old2, $new2) }
elseif ($c2.Contains($new2)) { Write-Host "  admin actions already fixed" -ForegroundColor Yellow }
else { throw "requireAdmin guard not found." }

# --- 3) profile page: delete the broken dead product block, drop unused Image import ---
$p3 = "src/app/(public)/[slug]/page.tsx"
$c3 = [System.IO.File]::ReadAllText($p3).Replace("`r`n", "`n")
$startMarker = '{false && (<Card className="overflow-hidden">'
$start = $c3.IndexOf($startMarker)
if ($start -ge 0) {
  $endMarker = '                ))}'
  $end = $c3.IndexOf($endMarker, $start)
  if ($end -lt 0) { throw "Could not find end of dead product block." }
  $end += $endMarker.Length
  $lineStart = $c3.LastIndexOf("`n", $start) + 1
  $c3 = $c3.Remove($lineStart, $end - $lineStart)
  Write-Host "  removed dead product JSX block" -ForegroundColor Green
} else {
  Write-Host "  no dead product block present" -ForegroundColor Yellow
}
if (-not $c3.Contains("<Image")) {
  $c3 = $c3.Replace('import Image from "next/image";' + "`n", "")
}
Write-Utf8 $p3 $c3

Write-Host "`nFIXED. Now: npx tsc --noEmit ; git add -A ; git commit -m 'fix: null-narrowing + remove dead product JSX' ; git push origin main" -ForegroundColor Cyan