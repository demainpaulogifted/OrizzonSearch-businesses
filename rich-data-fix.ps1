# rich-data-fix.ps1 - complete Maps-style structured data on every business profile
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath ".\package.json") -or -not (Test-Path -LiteralPath ".\src")) {
  throw "Run this from the repo root."
}
[System.IO.Directory]::SetCurrentDirectory((Get-Location).ProviderPath)
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupDir = Join-Path ".patch-backups" "rich-data-$stamp"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-NewFile {
  param([string]$Path, [string[]]$Lines, [switch]$Overwrite)
  if ((Test-Path -LiteralPath $Path) -and -not $Overwrite) { Write-Host ("exists, skipped: " + $Path) -ForegroundColor Yellow; return }
  $dir = Split-Path -Parent $Path
  if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  if (Test-Path -LiteralPath $Path) {
    Copy-Item -LiteralPath $Path -Destination (Join-Path $backupDir (($Path -replace '[^A-Za-z0-9._-]', '_'))) -Force
  }
  [System.IO.File]::WriteAllText((Join-Path (Get-Location).ProviderPath $Path), ($Lines -join "`n") + "`n", $utf8NoBom)
  Write-Host ("wrote " + $Path) -ForegroundColor Cyan
}

function Patch-File {
  param([string]$Path, [array]$Replacements)
  if (-not (Test-Path -LiteralPath $Path)) { throw "Missing file: $Path" }
  $full = (Resolve-Path -LiteralPath $Path).ProviderPath
  $text = [System.IO.File]::ReadAllText($full)
  $orig = $text
  $nl = "`n"; if ($orig.Contains("`r`n")) { $nl = "`r`n" }
  foreach ($r in $Replacements) {
    $old = ([string]$r.Old).Replace("`r`n", "`n")
    $new = ([string]$r.New).Replace("`r`n", "`n")
    if ($nl -eq "`r`n") { $old = $old.Replace("`n", "`r`n"); $new = $new.Replace("`n", "`r`n") }
    if ($text.Contains($new)) { Write-Host ("  = already applied: " + $r.Name) -ForegroundColor DarkGray; continue }
    if (-not $text.Contains($old)) { throw ("Anchor not found in " + $Path + " :: " + $r.Name) }
    $text = $text.Replace($old, $new)
    Write-Host ("  + " + $r.Name) -ForegroundColor Green
  }
  if ($text -ne $orig) {
    Copy-Item -LiteralPath $full -Destination (Join-Path $backupDir (($Path -replace '[^A-Za-z0-9._-]', '_'))) -Force
    [System.IO.File]::WriteAllText($full, $text, $utf8NoBom)
    Write-Host ("patched " + $Path) -ForegroundColor Cyan
  } else { Write-Host ("unchanged " + $Path) -ForegroundColor DarkGray }
}

# ---------- 1) Full rewrite of seo-rich.ts with complete structured data ----------
$f = @(
'import { siteUrl } from "@/lib/seo";',
'',
'type Hours = { weekday: number; opensAt: string | null; closesAt: string | null; isClosed: boolean };',
'type Review = { author: string; rating: number; title: string | null; body: string; date: string };',
'',
'// Map directory category slugs to schema.org business subtypes so indexing',
'// platforms understand what the business is (the category line in Maps listings).',
'const CATEGORY_SCHEMA: Record<string, string> = {',
'  "restaurants-food": "Restaurant",',
'  "shopping-retail": "Store",',
'  "health-wellness": "MedicalBusiness",',
'  "real-estate": "RealEstateAgent",',
'  "technology-it": "ProfessionalService",',
'  "education-training": "EducationalOrganization",',
'  "automotive": "AutoRepair",',
'  "business-services": "ProfessionalService",',
'  "travel-tourism": "TravelAgency",',
'  "beauty-personal-care": "BeautySalon",',
'  "fashion-clothing": "ClothingStore",',
'  "home-furniture": "FurnitureStore",',
'  "electronics-gadgets": "ElectronicsStore",',
'  "media-publishing": "ProfessionalService",',
'  "arts-entertainment": "EntertainmentBusiness",',
'  "sports-fitness": "SportsActivityLocation",',
'  "agriculture-farming": "LocalBusiness",',
'  "construction-building": "GeneralContractor",',
'  "legal-services": "LegalService",',
'  "finance-insurance": "FinancialService",',
'  "logistics-delivery": "ProfessionalService",',
'  "hotels-lodging": "Hotel",',
'  "events-occasions": "ProfessionalService",',
'  "photography-videography": "ProfessionalService",',
'  "cleaning-services": "HomeAndConstructionBusiness",',
'  "religious-organizations": "PlaceOfWorship",',
'  "non-profit-ngo": "NGO",',
'  "government-public-services": "GovernmentOrganization",',
'  "pet-services": "LocalBusiness",',
'  "beauty-salons-spas": "BeautySalon",',
'  "bars-nightlife": "BarOrPub",',
'  "cafes-bakeries": "CafeOrCoffeeShop",',
'  "pharmacies": "Pharmacy",',
'  "hospitals-clinics": "MedicalClinic",',
'  "oil-gas-energy-services": "ProfessionalService",',
'};',
'',
'export function richBusinessJsonLd(i: {',
'  name: string; slug: string; description: string | null; tagline: string | null;',
'  phone: string | null; website: string | null; logoUrl: string | null; coverImageUrl: string | null;',
'  addressLine1: string | null; city: string | null; state: string | null; postalCode: string | null; country: string | null;',
'  latitude: number | null; longitude: number | null; categoryName: string | null;',
'  keywords: string[]; sameAs: string[]; rating: number; reviewCount: number; reviews: Review[]; hours: Hours[];',
'  categorySlug?: string | null;',
'  galleryUrls?: string[];',
'  publicPhones?: string[];',
'  publicEmails?: string[];',
'  googleMapsUrl?: string | null;',
'}) {',
'  const profileUrl = siteUrl(`/${i.slug}`);',
'  const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];',
'  const dedupe = (arr: string[]) => [...new Set(arr)];',
'  // Profile picture first, then banner, then the storefront gallery.',
'  const images = dedupe([i.logoUrl, i.coverImageUrl, ...(i.galleryUrls ?? [])].filter((x): x is string => !!x));',
'  const phones = dedupe([i.phone, ...(i.publicPhones ?? [])].filter((x): x is string => !!x));',
'  const links = dedupe([profileUrl, i.website, ...i.sameAs].filter((x): x is string => !!x));',
'  const hoursSpec = i.hours.filter((h) => !h.isClosed && h.opensAt && h.closesAt).map((h) => ({',
'    "@type": "OpeningHoursSpecification", dayOfWeek: days[h.weekday], opens: h.opensAt!.slice(0, 5), closes: h.closesAt!.slice(0, 5),',
'  }));',
'  const addressText = [i.name, i.addressLine1, i.city, i.state, i.country].filter(Boolean).join(", ");',
'  const hasMap = i.googleMapsUrl',
'    || (i.latitude != null && i.longitude != null ? `https://www.google.com/maps/search/?api=1&query=${i.latitude},${i.longitude}` : null)',
'    || (addressText ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(addressText)}` : null);',
'  const subtype = i.categorySlug ? CATEGORY_SCHEMA[i.categorySlug] : undefined;',
'  const keywordList = [i.categoryName, ...i.keywords].filter((x): x is string => !!x);',
'  const node: Record<string, unknown> = {',
'    "@context": "https://schema.org",',
'    "@type": subtype || "LocalBusiness",',
'    "@id": `${profileUrl}#business`,',
'    name: i.name,',
'    url: i.website || profileUrl,',
'    description: i.description || i.tagline || undefined,',
'    slogan: i.tagline || undefined,',
'    image: images.length ? images : undefined,',
'    logo: i.logoUrl || undefined,',
'    telephone: phones.length ? (phones.length === 1 ? phones[0] : phones) : undefined,',
'    keywords: keywordList.length ? keywordList.join(", ") : undefined,',
'    sameAs: links.length ? links : undefined,',
'    hasMap: hasMap || undefined,',
'    address: {',
'      "@type": "PostalAddress",',
'      streetAddress: i.addressLine1 || undefined,',
'      addressLocality: i.city || undefined,',
'      addressRegion: i.state || undefined,',
'      postalCode: i.postalCode || undefined,',
'      addressCountry: i.country || undefined,',
'    },',
'    geo: i.latitude != null && i.longitude != null ? { "@type": "GeoCoordinates", latitude: i.latitude, longitude: i.longitude } : undefined,',
'    openingHoursSpecification: hoursSpec.length ? hoursSpec : undefined,',
'  };',
'  if (i.publicEmails && i.publicEmails.length) {',
'    node.contactPoint = i.publicEmails.map((e) => ({ "@type": "ContactPoint", contactType: "customer service", email: e }));',
'  }',
'  if (i.reviewCount > 0) node.aggregateRating = { "@type": "AggregateRating", ratingValue: i.rating, reviewCount: i.reviewCount, bestRating: 5, worstRating: 1 };',
'  if (i.reviews.length) node.review = i.reviews.map((r) => ({',
'    "@type": "Review",',
'    author: { "@type": "Person", name: r.author },',
'    reviewRating: { "@type": "Rating", ratingValue: r.rating, bestRating: 5 },',
'    name: r.title || undefined,',
'    reviewBody: r.body,',
'    datePublished: r.date?.slice(0, 10),',
'  }));',
'  return node;',
'}',
'',
'export function breadcrumbJsonLd(items: { name: string; path: string }[]) {',
'  return {',
'    "@context": "https://schema.org",',
'    "@type": "BreadcrumbList",',
'    itemListElement: items.map((it, idx) => ({ "@type": "ListItem", position: idx + 1, name: it.name, item: siteUrl(it.path) })),',
'  };',
'}',
'',
'export function itemListJsonLd(name: string, paths: string[]) {',
'  return {',
'    "@context": "https://schema.org",',
'    "@type": "ItemList",',
'    name,',
'    numberOfItems: paths.length,',
'    itemListElement: paths.map((p, idx) => ({ "@type": "ListItem", position: idx + 1, url: siteUrl(p) })),',
'  };',
'}'
)
Write-NewFile "src\lib\seo-rich.ts" $f -Overwrite

# ---------- 2) Profile page: feed the new fields into the JSON-LD ----------
Patch-File "src\app\(public)\[slug]\page.tsx" @(
  @{ Name = "pass gallery, phones, emails, maps, category slug"; Old = '    categoryName: (b.category as any)?.name ?? null,'; New = ('    categoryName: (b.category as any)?.name ?? null,' + "`n" + '    categorySlug: (b.category as any)?.slug ?? null,' + "`n" + '    galleryUrls: galleryImages.map((g) => g.src),' + "`n" + '    publicPhones: Array.isArray(b.public_phones) ? b.public_phones : [],' + "`n" + '    publicEmails: Array.isArray(b.public_emails) ? b.public_emails : [],' + "`n" + '    googleMapsUrl: b.google_maps_url ?? null,') }
)

Write-Host "`nRich data patch complete. Backups in $backupDir" -ForegroundColor Cyan
Write-Host "Next: npm run typecheck, npm run build, then commit + push." -ForegroundColor Cyan
