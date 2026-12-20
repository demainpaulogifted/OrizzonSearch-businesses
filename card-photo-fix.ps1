# card-photo-fix.ps1 - profile-picture-first cards for NEW businesses only
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath ".\package.json") -or -not (Test-Path -LiteralPath ".\src")) {
  throw "Run this from the repo root (folder with package.json and src)."
}
[System.IO.Directory]::SetCurrentDirectory((Get-Location).ProviderPath)

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupDir = Join-Path ".patch-backups" "card-photo-$stamp"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$imp = 'import { cardPhoto } from "@/lib/business/card-photo";'

function Patch-File {
  param([string]$Path, [array]$Replacements)
  if (-not (Test-Path -LiteralPath $Path)) { throw "Missing file: $Path" }
  $full = (Resolve-Path -LiteralPath $Path).ProviderPath
  $text = [System.IO.File]::ReadAllText($full)
  $orig = $text
  $nl = "`n"; if ($orig.Contains("`r`n")) { $nl = "`r`n" }
  foreach ($r in $Replacements) {
    $old = $r.Old
    $new = ([string]$r.New).Replace("`r`n", "`n")
    if ($nl -eq "`r`n") { $new = $new.Replace("`n", "`r`n") }
    if ($text.Contains($new)) { Write-Host ("  = already applied: " + $r.Name) -ForegroundColor DarkGray; continue }
    if (-not $text.Contains($old)) { throw ("Anchor not found in " + $Path + " :: " + $r.Name) }
    $text = $text.Replace($old, $new)
    Write-Host ("  + " + $r.Name) -ForegroundColor Green
  }
  if ($text -ne $orig) {
    $bakName = ($Path -replace '[^A-Za-z0-9._-]', '_')
    Copy-Item -LiteralPath $full -Destination (Join-Path $backupDir $bakName) -Force
    [System.IO.File]::WriteAllText($full, $text, $utf8NoBom)
    Write-Host ("patched " + $Path) -ForegroundColor Cyan
  } else { Write-Host ("unchanged " + $Path) -ForegroundColor DarkGray }
}

# 1) Shared helper with cutoff = NOW (everything registered after this is "new")
$helperPath = "src\lib\business\card-photo.ts"
if (Test-Path -LiteralPath $helperPath) {
  Write-Host "card-photo.ts exists - keeping its existing cutoff." -ForegroundColor Yellow
} else {
  $cutoff = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffZ")
  $lines = @(
    '// Card photo policy: profile-picture-first for NEW businesses only.',
    '// Businesses created on/after this cutoff show their profile picture (logo_url)',
    '// on discovery cards. Older businesses keep the original cover-first look.',
    '// Pure helper - safe to import from server and client components.',
    ('export const PROFILE_FIRST_CUTOFF_ISO = "' + $cutoff + '";'),
    'const CUTOFF_MS = Date.parse(PROFILE_FIRST_CUTOFF_ISO);',
    '',
    'export function cardPhoto(',
    '  logoUrl?: string | null,',
    '  coverImageUrl?: string | null,',
    '  createdAt?: string | null',
    '): string | null {',
    '  const ts = createdAt ? Date.parse(createdAt) : NaN;',
    '  const profileFirst = Number.isFinite(ts) && ts >= CUTOFF_MS;',
    '  if (profileFirst) return logoUrl || coverImageUrl || null;',
    '  return coverImageUrl || logoUrl || null;',
    '}'
  )
  [System.IO.File]::WriteAllText((Join-Path (Get-Location).ProviderPath $helperPath), ($lines -join "`n") + "`n", $utf8NoBom)
  Write-Host ("created " + $helperPath + " | cutoff " + $cutoff) -ForegroundColor Cyan
}

# 2) Homepage feed
Patch-File "src\app\page.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { PersonalizedFeed } from "@/components/home/personalized-feed";'; New = ('import { PersonalizedFeed } from "@/components/home/personalized-feed";' + "`n" + $imp) },
  @{ Name = "select created_at"; Old = 'logo_url,cover_image_url,updated_at,'; New = 'logo_url,cover_image_url,created_at,updated_at,' },
  @{ Name = "photo rule"; Old = 'photo: b.cover_image_url ?? b.logo_url ?? MORE_BUSINESSES[0].photo,'; New = 'photo: cardPhoto(b.logo_url, b.cover_image_url, (b as any).created_at) ?? MORE_BUSINESSES[0].photo,' }
)

# 3) Home featured/new sections
Patch-File "src\components\home\sections.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { BusinessCard as SharedCard } from "@/components/business/business-card";'; New = ('import { BusinessCard as SharedCard } from "@/components/business/business-card";' + "`n" + $imp) },
  @{ Name = "photo rule"; Old = 'photo: b.cover_image_url || b.logo_url,'; New = 'photo: cardPhoto(b.logo_url, b.cover_image_url, b.created_at),' }
)

# 4) Top Businesses
Patch-File "src\app\(public)\top-businesses\page.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { BusinessCard, regionName } from "@/components/business/business-card";'; New = ('import { BusinessCard, regionName } from "@/components/business/business-card";' + "`n" + $imp) },
  @{ Name = "select created_at"; Old = 'id, name, slug, tagline, logo_url, cover_image_url, verification_status,'; New = 'id, name, slug, tagline, logo_url, cover_image_url, verification_status, created_at,' },
  @{ Name = "photo rule"; Old = 'photo={b.cover_image_url || b.logo_url}'; New = 'photo={cardPhoto(b.logo_url, b.cover_image_url, (b as any).created_at)}' }
)

# 5) Search server action: carry created_at through to results
Patch-File "src\lib\search\actions.ts" @(
  @{ Name = "select created_at"; Old = 'id, name, slug, tagline, logo_url, cover_image_url, verification_status,'; New = 'id, name, slug, tagline, logo_url, cover_image_url, verification_status, created_at,' },
  @{ Name = "SearchResult.createdAt"; Old = 'logoUrl: string | null; coverImageUrl: string | null; categoryName: string | null;'; New = 'logoUrl: string | null; coverImageUrl: string | null; createdAt: string | null; categoryName: string | null;' },
  @{ Name = "SearchRow.created_at"; Old = 'cover_image_url: string | null; verification_status: string;'; New = 'cover_image_url: string | null; verification_status: string; created_at?: string | null;' },
  @{ Name = "map createdAt"; Old = 'logoUrl: r.logo_url, coverImageUrl: r.cover_image_url,'; New = 'logoUrl: r.logo_url, coverImageUrl: r.cover_image_url, createdAt: r.created_at ?? null,' }
)

# 6) Search / Near-me result cards
Patch-File "src\app\(public)\search\client.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { BusinessCard } from "@/components/business/business-card";'; New = ('import { BusinessCard } from "@/components/business/business-card";' + "`n" + $imp) },
  @{ Name = "photo rule"; Old = 'photo={item.coverImageUrl || item.logoUrl}'; New = 'photo={cardPhoto(item.logoUrl, item.coverImageUrl, item.createdAt)}' }
)

# 7) Shared discovery query: carry created_at
Patch-File "src\lib\discover.ts" @(
  @{ Name = "PublishedBusiness.created_at"; Old = 'updated_at?: string | null;'; New = ("updated_at?: string | null;`n  created_at?: string | null;") },
  @{ Name = "select created_at"; Old = 'verification_status, updated_at,'; New = 'verification_status, updated_at, created_at,' }
)

# 8) City pages
Patch-File "src\app\(public)\locations\[city]\page.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { BusinessCard } from "@/components/business/business-card";'; New = ('import { BusinessCard } from "@/components/business/business-card";' + "`n" + $imp) },
  @{ Name = "photo rule"; Old = 'photo={b.cover_image_url || b.logo_url}'; New = 'photo={cardPhoto(b.logo_url, b.cover_image_url, b.created_at)}' }
)

# 9) Discover place pages
Patch-File "src\app\(public)\discover\[slug]\page.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { BusinessCard } from "@/components/business/business-card";'; New = ('import { BusinessCard } from "@/components/business/business-card";' + "`n" + $imp) },
  @{ Name = "photo rule"; Old = 'photo: b.cover_image_url || b.logo_url,'; New = 'photo: cardPhoto(b.logo_url, b.cover_image_url, b.created_at),' }
)

# 10) Category pages
Patch-File "src\app\(public)\categories\[slug]\page.tsx" @(
  @{ Name = "import cardPhoto"; Old = 'import { siteUrl } from "@/lib/seo";'; New = ('import { siteUrl } from "@/lib/seo";' + "`n" + $imp) },
  @{ Name = "select created_at"; Old = 'logo_url,cover_image_url,verification_status,category:'; New = 'logo_url,cover_image_url,verification_status,created_at,category:' },
  @{ Name = "photo rule"; Old = 'const photo = b.cover_image_url || b.logo_url;'; New = 'const photo = cardPhoto(b.logo_url, b.cover_image_url, b.created_at);' }
)

Write-Host "`nScanning for leftover cover-first card logic..." -ForegroundColor Yellow
$hits = Get-ChildItem -Path src -Recurse -Include *.ts,*.tsx | Select-String -Pattern 'cover_image_url\s*(\|\||\?\?)\s*b\.logo_url|coverImageUrl\s*\|\|\s*item\.logoUrl'
if ($hits) { $hits | ForEach-Object { Write-Host ("  LEFTOVER " + $_.Path + ":" + $_.LineNumber) -ForegroundColor Red } }
else { Write-Host "  clean - all card builders now use cardPhoto()." -ForegroundColor Green }
Write-Host "`nDone. Backups in $backupDir. Next: npm run typecheck, npm run build, then commit + push." -ForegroundColor Cyan
