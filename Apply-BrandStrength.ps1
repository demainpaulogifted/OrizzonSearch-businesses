# Apply-BrandStrength.ps1 - OrizzonSearch brand SEO hardening (Dec 27, 2026)
# Profiles stay indexable. Run from repo root: powershell -NoProfile -ExecutionPolicy Bypass -File .\Apply-BrandStrength.ps1
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$enc = New-Object System.Text.UTF8Encoding($false)

function Read-Text($p) { ([IO.File]::ReadAllText((Join-Path $PSScriptRoot $p))).Replace("`r`n", "`n") }
function Write-Text($p, $c) {
  $full = Join-Path $PSScriptRoot $p
  $dir = Split-Path $full -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [IO.File]::WriteAllText($full, $c.Replace("`r`n", "`n"), $enc)
}
function Patch($p, $old, $new) {
  $old = $old.Replace("`r`n", "`n"); $new = $new.Replace("`r`n", "`n")
  $t = Read-Text $p
  # Smart idempotency: if new is a subset of old (removals), "applied" means old is gone.
  $applied = if ($old.Contains($new)) { -not $t.Contains($old) } else { $t.Contains($new) }
  if ($applied) { Write-Host "SKIP (already applied): $p"; return }
  if (-not $t.Contains($old)) { throw "ANCHOR NOT FOUND in $p - repo changed; aborting so nothing breaks." }
  Write-Text $p $t.Replace($old, $new)
  Write-Host "PATCHED: $p"
}

try { git pull --ff-only } catch { Write-Host "NOTE: git pull skipped (offline or local changes) - continuing." }

# 1) Homepage: WebSite + Organization JSON-LD
Patch "src/app/page.tsx" 'import { cardPhoto } from "@/lib/business/card-photo";' @'
import { cardPhoto } from "@/lib/business/card-photo";
import { websiteJsonLd, organizationJsonLd } from "@/lib/seo";
'@
Patch "src/app/page.tsx" '      <Hero />' @'
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(websiteJsonLd()) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(organizationJsonLd()) }} />
      <Hero />
'@
$seo = Read-Text "src/lib/seo.ts"
if ($seo.Contains("organizationJsonLd")) { Write-Host "SKIP: organizationJsonLd already in seo.ts" } else {
  Write-Text "src/lib/seo.ts" ($seo.TrimEnd() + "`n`n" + @'
export function organizationJsonLd() {
  return {
    "@context": "https://schema.org",
    "@type": "Organization",
    name: "OrizzonSearch Business",
    url: siteUrl("/"),
    logo: siteUrl("/og-image.png"),
    description:
      "OrizzonSearch Business is an independent online business directory. Find businesses near you with photos, opening hours, reviews and one-tap contact.",
  };
}
'@ + "`n")
  Write-Host "PATCHED: src/lib/seo.ts (organizationJsonLd)"
}

# 2) Descriptive cover alt text
Patch "src/app/(public)/[slug]/profile-maps-shell.tsx" `
  '<Image src={coverUrl} alt="" fill priority className="object-cover" sizes="100vw" />' `
  '<Image src={coverUrl} alt={name + (city ? " in " + city : "")} fill priority className="object-cover" sizes="100vw" />'
Patch "src/components/profile/similar-businesses.tsx" `
  '<Image src={r.cover_image_url} alt="" fill' `
  '<Image src={r.cover_image_url} alt={r.name} fill'

# 3) Honest "New" badge instead of fake 0.0 / 0.1 ratings (shared Stars component + sources)
Patch "src/components/ui.tsx" @'
export function Stars({ rating, reviewsLabel }: { rating: number; reviewsLabel?: string }) {
  return (
    <span className="inline-flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
      <Star className="size-3.5 fill-accent-400 text-accent-400" aria-hidden />
      <span className="font-bold text-amber-600">{rating.toFixed(1)}</span>
      {reviewsLabel ? <span className="text-navy-600/90">({reviewsLabel} reviews)</span> : null}
    </span>
  );
}
'@ @'
export function Stars({ rating, reviewsLabel }: { rating: number; reviewsLabel?: string }) {
  if (!(rating > 0)) {
    return (
      <span className="inline-flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
        <Star className="size-3.5 text-navy-300" aria-hidden />
        <span className="font-bold text-navy-600">New</span>
        <span className="text-navy-600/90">(No reviews yet)</span>
      </span>
    );
  }
  return (
    <span className="inline-flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
      <Star className="size-3.5 fill-accent-400 text-accent-400" aria-hidden />
      <span className="font-bold text-amber-600">{rating.toFixed(1)}</span>
      {reviewsLabel ? <span className="text-navy-600/90">({reviewsLabel} reviews)</span> : null}
    </span>
  );
}
'@
Patch "src/components/home/sections.tsx" `
  'let rating = typeof b.rating === "number" ? b.rating : 0.1;' `
  'let rating = typeof b.rating === "number" ? b.rating : 0;'
Patch "src/components/home/sections.tsx" '/ revs.length : 0.1,' '/ revs.length : 0,'
Patch "src/app/(public)/discover/[slug]/page.tsx" 'rating: rating.avg || 0.1,' 'rating: rating.avg || 0,'

# 4) noindex thin pages (profiles, guides, city/category pages untouched)
Patch "src/app/(auth)/login/page.tsx" `
  'export const metadata: Metadata = { title: "Sign in" };' `
  'export const metadata: Metadata = { title: "Sign in", robots: { index: false, follow: true } };'
Patch "src/app/(auth)/signup/page.tsx" `
  'export const metadata: Metadata = { title: "Create account" };' `
  'export const metadata: Metadata = { title: "Create account", robots: { index: false, follow: true } };'
Patch "src/app/(public)/search/page.tsx" `
  'export const metadata: Metadata = { title: "Search businesses" };' `
  'export const metadata: Metadata = { title: "Search businesses", robots: { index: false, follow: true } };'
Patch "src/app/(account)/following/page.tsx" `
  'export const metadata: Metadata = { title: "Following" };' `
  'export const metadata: Metadata = { title: "Following", robots: { index: false, follow: true } };'

# 5) Sitemap: drop /search (now noindex)
Patch "src/app/sitemap.xml/route.ts" `
  '"/", "/categories", "/top-businesses", "/locations", "/search",' `
  '"/", "/categories", "/top-businesses", "/locations",'

# 6) Remove leftover /biz redirect-hop links in home cards
Patch "src/components/home/sections.tsx" '/biz/${b.slug}' '/${b.slug}'

# 7) IndexNow: key file + ping script + npm command
$key = "39963b6bd735f46cd45f36f6ec14ea8b"
Write-Text "public/$key.txt" $key
Write-Text "scripts/indexnow.mjs" @'
// Ping IndexNow (Bing, Yandex, Seznam, Naver) with every URL in the live sitemap.
// Run after deploy:  npm run indexnow
const SITE = "https://orizzonsearch.com";
const KEY = "39963b6bd735f46cd45f36f6ec14ea8b";
const xml = await (await fetch(SITE + "/sitemap.xml", { headers: { "User-Agent": "OrizzonSearch-IndexNow" } })).text();
const urlList = [...xml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]).filter((u) => u.startsWith(SITE));
if (!urlList.length) { console.error("No URLs found in sitemap"); process.exit(1); }
const res = await fetch("https://api.indexnow.org/indexnow", {
  method: "POST",
  headers: { "Content-Type": "application/json; charset=utf-8" },
  body: JSON.stringify({ host: "orizzonsearch.com", key: KEY, keyLocation: SITE + "/" + KEY + ".txt", urlList }),
});
console.log("IndexNow status:", res.status, "| URLs submitted:", urlList.length);
'@
Patch "package.json" '"typecheck": "tsc --noEmit"' @'
"typecheck": "tsc --noEmit",
    "indexnow": "node scripts/indexnow.mjs"
'@

# 8) ANA Industries data fix (run once in Supabase SQL Editor - it is DB data, not code)
Write-Text "supabase/fixes/2026-12-27-ana-industries.sql" @'
-- Run once in Supabase Dashboard > SQL Editor.
-- Fixes the ltd -> Limited import corruption for ANA Industries.
-- Website verified against NOG/PETAN listings: anaindustriesltd.com
update public.businesses
set website = 'https://www.anaindustriesltd.com',
    public_emails = array['ana@anaindustriesltd.net']
where slug = 'ana-industries-limited';
'@
Write-Host "SAVED: supabase/fixes/2026-12-27-ana-industries.sql"

# Typecheck if dependencies are installed (cheap; skips on fresh clones)
if (Test-Path (Join-Path $PSScriptRoot "node_modules")) {
  npm run typecheck
  if ($LASTEXITCODE -ne 0) { throw "Typecheck failed - NOT pushing. Send me the error output." }
} else { Write-Host "NOTE: node_modules missing - skipped typecheck; Vercel will build on push." }

$changes = git status --porcelain
if ($changes) {
  git add -A
  git commit -m "feat(seo): brand hardening - home WebSite+Organization JSON-LD, cover alt text, honest New badge for unrated cards, noindex auth/search/placeholder pages, IndexNow ping, drop /biz links, ANA fix SQL"
  git push
  Write-Host "PUSHED. Vercel will deploy automatically."
} else { Write-Host "Nothing to commit - everything already applied." }

Write-Host ""
Write-Host "NEXT (after Vercel deploy finishes):"
Write-Host "  1) npm run indexnow   <- pings Bing/Yandex with all sitemap URLs"
Write-Host "  2) Supabase SQL Editor: run supabase/fixes/2026-12-27-ana-industries.sql"
Write-Host "  3) Search Console: Request Indexing for the 7 pending profiles"