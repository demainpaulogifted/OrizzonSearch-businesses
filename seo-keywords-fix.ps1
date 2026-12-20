# seo-keywords-fix.ps1 - keyword strength: sitemap, metadata, guides, near-me, about, footer
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath ".\package.json") -or -not (Test-Path -LiteralPath ".\src")) {
  throw "Run this from the repo root (folder with package.json and src)."
}
[System.IO.Directory]::SetCurrentDirectory((Get-Location).ProviderPath)
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupDir = Join-Path ".patch-backups" "seo-keywords-$stamp"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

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

# ---------- 1) New guide topics + boosts for existing guides ----------
$g = @(
'export type GuideTopic = { title: string; description: string; body: string[]; faq: { q: string; a: string }[] };',
'',
'// Extra guide topics merged into /guides/[slug] at module load.',
'export const EXTRA_TOPICS: Record<string, GuideTopic> = {',
'  "google-business-profile-alternative": {',
'    title: "Google Business Profile alternative: get discovered with a business directory listing",',
'    description: "Looking for a Google Business Profile alternative? OrizzonSearch is an online business directory where customers find businesses near them by city, category and reviews - no Google account required.",',
'    body: [',
'      "A Google Business Profile puts your business on Google Maps and Search, and it is free. But it is not the only way customers find you. Many people search business directories directly, browse by category, or look for businesses near them without opening Google Maps at all.",',
'      "OrizzonSearch Business is a Google Business Profile alternative built for local discovery. You create one rich business profile with photos, opening hours, products, services, phone numbers and directions. Your profile is published to a personalised home feed, category pages, city pages and near-me search.",',
'      "Why add a directory listing on top of Google? Three reasons. First, diversification: if your Google profile is suspended or not showing, customers can still find you. Second, intent: directory visitors are actively comparing businesses, reading reviews and choosing who to contact. Third, coverage: every published profile is added to the sitemap and indexed by search engines worldwide.",',
'      "Setting up is simple: add your business name, category and location, upload a profile picture, a banner and storefront photos, add your opening hours and contact details, then publish. Your listing starts appearing in search results, city pages like Businesses in Lagos and Businesses in Port Harcourt, and near-me results for visitors close to you.",',
'      "The best strategy is not either-or. Keep your free Google Business Profile for Maps, and add an OrizzonSearch listing so you are discoverable in a second ecosystem. Two indexed profiles mean two chances to be found for the same search."',
'    ],',
'    faq: [',
'      { q: "What is the best Google Business Profile alternative?", a: "A business directory that publishes an indexed public profile with reviews, hours and directions. OrizzonSearch Business is an independent alternative: your listing appears in search, category pages, city pages and near-me results, separate from Google." },',
'      { q: "Is OrizzonSearch a Google product?", a: "No. OrizzonSearch Business is an independent business discovery platform and is not affiliated with Google. Google Business Profile and Google Merchant Center are separate Google services." },',
'      { q: "Can I use both Google Business Profile and OrizzonSearch?", a: "Yes, and it is recommended. Keep your Google profile for Maps and add an OrizzonSearch listing for directory search, city pages and near-me discovery. Two indexed profiles double your chances of being found." },',
'      { q: "Do I need a Google account to list my business?", a: "No. You create an OrizzonSearch account with your email, add your business details and publish. No Google account is required." }',
'    ],',
'  },',
'  "add-business-to-google-maps": {',
'    title: "How to add your business to Google Maps for free (and get found beyond Google)",',
'    description: "Step-by-step: add your business to Google Maps with a free Google Business Profile, verify it, and list it on OrizzonSearch so customers find you in directories and near-me search too.",',
'    body: [',
'      "To add your business to Google Maps you create a free Google Business Profile at google.com/business. Sign in with a Google account, enter your business name, category and address, choose whether you visit customers or serve them at your location, and add your phone number and website.",',
'      "Google then asks you to verify the business, usually by postcard, phone, email or video. Verification can take days. Until it completes, your business may not appear on Maps - and even after verification, changes can take time to show.",',
'      "While you wait, you can be discoverable elsewhere. Create an OrizzonSearch Business listing: add your name, category, location, opening hours, profile picture, banner and storefront photos. Published profiles appear in directory search, city pages and near-me results, and are submitted to search engines through the sitemap.",',
'      "Tips that help both platforms: use the exact same business name, address and phone number everywhere (consistency builds trust with search engines), add real photos, keep opening hours current, and ask happy customers for reviews.",',
'      "Once your Google profile is live, keep it updated. Then maintain your directory listing too. Customers who search business near me on OrizzonSearch see your profile with ratings, hours and one-tap directions - even if they never open Google Maps."',
'    ],',
'    faq: [',
'      { q: "How do I add my business to Google Maps?", a: "Create a free Google Business Profile at google.com/business, enter your business name, category and address, then complete verification (postcard, phone, email or video). After verification your business can appear on Maps and Search." },',
'      { q: "How long does it take to appear on Google Maps?", a: "Verification usually takes a few days to two weeks depending on the method. After verification, new profiles can take additional days to surface in Maps results." },',
'      { q: "Can customers find my business before Google verification?", a: "Yes - on other platforms. An OrizzonSearch listing is published after review and appears in directory search, city pages and near-me results independently of Google." }',
'    ],',
'  },',
'  "google-business-profile-not-showing": {',
'    title: "Google Business Profile not showing? Common causes and how to get found anyway",',
'    description: "Google Business Profile not showing in Maps or Search? Check verification, suspension, categories and proximity - and add a directory listing so customers can still find you.",',
'    body: [',
'      "If your Google Business Profile is not showing, the most common causes are: the profile is not verified yet, it was suspended for policy reasons, the address or service area is wrong, the category does not match the search, or the searcher is too far from your location. Google also filters duplicate listings.",',
'      "Start with the basics: open your profile dashboard and check the verification status. If verification is pending, complete it. If the profile is suspended, review the guidelines (real storefront, accurate name without keyword stuffing, valid address) and request reinstatement.",',
'      "Check your category and services. A profile categorised as a restaurant will not show for searches about plumbing. Make sure the primary category matches what customers search for, and add services and products.",',
'      "Proximity matters: Maps ranks nearby businesses first. If you search from far away you may not see your own listing. Search from near your address, or check the profile directly in Maps.",',
'      "While you fix Google, do not stay invisible. Publish an OrizzonSearch Business listing so customers searching the directory, browsing your city page or using business near me can still find your phone number, hours, photos and directions. A second indexed profile is also insurance against future suspensions."',
'    ],',
'    faq: [',
'      { q: "Why is my Google Business Profile not showing?", a: "Usually because verification is incomplete, the profile is suspended, the category does not match the query, the address is wrong, or the searcher is far from your location. Check verification status first, then category and address." },',
'      { q: "How long does Google Business Profile reinstatement take?", a: "Reinstatement reviews typically take several days to a few weeks. Keep your information accurate and avoid editing the profile repeatedly while the review is pending." },',
'      { q: "How can customers find my business while Google is fixed?", a: "Publish a listing on a business directory like OrizzonSearch. Your profile with reviews, hours and directions appears in directory search, city pages and near-me results independently of Google." }',
'    ],',
'  },',
'  "list-my-business-free": {',
'    title: "List my business online: business listing sites that actually bring customers",',
'    description: "Want to list your business online? Compare business listing sites, see what a strong listing needs, and publish an OrizzonSearch profile that appears in search, city pages and near-me results.",',
'    body: [',
'      "Search for list my business online and you will find dozens of business listing sites: general directories, local directories, industry directories and map platforms. The goal is not to be listed everywhere - it is to be listed where customers actually look, with a profile complete enough to win the click.",',
'      "A strong business listing has: the exact business name, the right category, a real address and service area, current opening hours, a phone number customers can tap, a website link, a profile picture, a cover banner, real storefront photos, and reviews. Missing fields cost you visibility and trust.",',
'      "OrizzonSearch Business is built around that checklist. The listing wizard asks for your profile picture, banner and three to five storefront photos, your hours, location and contact details. Published profiles get a public page with reviews, an entry in the sitemap for search engines, and placement in category pages, city pages and the personalised home feed.",',
'      "Listing fees vary by platform. Some directories charge monthly subscriptions; OrizzonSearch uses a one-time listing fee for your location, shown before you pay. Browsing and searching the directory is always free for customers.",',
'      "After publishing, keep the listing alive: respond to reviews, update hours for holidays, refresh photos, and add products or services. Active profiles collect more views, more reviews and better placement in near-me results."',
'    ],',
'    faq: [',
'      { q: "Where can I list my business online?", a: "Start with a free Google Business Profile for Maps, then add a business directory listing such as OrizzonSearch Business for directory search, city pages and near-me discovery. Industry-specific directories can add extra coverage." },',
'      { q: "Is it free to list a business on OrizzonSearch?", a: "Searching and browsing are free. Publishing a business listing uses a one-time listing fee for your country, displayed before checkout - no monthly subscription." },',
'      { q: "What do I need to create a business listing?", a: "Business name and category, location and address, opening hours, phone number, a profile picture, a banner image and three to five storefront photos or videos. Reviews and products can be added after publishing." },',
'      { q: "How long until my listing appears in Google?", a: "Published profiles enter the sitemap immediately. Search engines typically crawl new sitemap entries within days, though indexing time varies." }',
'    ],',
'  },',
'};',
'',
'// Extra paragraphs + FAQs appended to the existing guides.',
'export const GUIDE_BOOSTS: Record<string, { body: string[]; faq: { q: string; a: string }[] }> = {',
'  "google-business-profile": {',
'    body: [',
'      "Beyond Maps: a Google Business Profile works best alongside a directory listing. OrizzonSearch publishes your profile to category pages, city pages like Businesses in Enugu and Port Harcourt, and a personalised feed - surfaces Google does not cover.",',
'      "If your Google profile is ever suspended or not showing, a second indexed profile keeps your phone number, hours and directions discoverable while you fix it."',
'    ],',
'    faq: [',
'      { q: "What is a Google Business Profile alternative?", a: "A business directory listing with an indexed public profile. OrizzonSearch Business is an independent alternative with reviews, hours, photos and near-me search." },',
'      { q: "Can I have both a Google profile and a directory listing?", a: "Yes. Consistent name, address and phone across both profiles improves trust and gives customers two ways to find you." }',
'    ],',
'  },',
'  "google-merchant-center": {',
'    body: [',
'      "If you sell products online, Merchant Center covers Shopping ads. For the local side - customers searching business near me, browsing a city directory or comparing services - a discovery profile with reviews and hours does the work Merchant Center cannot.",',
'      "OrizzonSearch profiles support products and services alongside reviews, opening hours and directions, so your catalogue and your local presence live on one indexed page."',
'    ],',
'    faq: [',
'      { q: "Do I need Google Merchant Center for local services?", a: "No. Merchant Center is for product listings in Google Shopping. Local services are better served by a Google Business Profile plus a directory listing with reviews and hours." }',
'    ],',
'  },',
'  "discover-my-business-online": {',
'    body: [',
'      "One more channel: business directories. Customers who search a directory are comparing options right now - a complete profile with photos, hours and reviews wins those clicks.",',
'      "Consistency helps search engines trust you: use the same business name, address and phone number on your website, your Google profile and your directory listings."',
'    ],',
'    faq: [',
'      { q: "How do customers find my business without Google?", a: "Through business directories, city pages, category pages, near-me search, social links and word of mouth. An indexed OrizzonSearch profile covers the directory and near-me channels." }',
'    ],',
'  },',
'  "business-near-me": {',
'    body: [',
'      "OrizzonSearch also indexes city and state pages, so the same inventory powers browsing without location sharing: open Businesses in your city, filter by category, and contact the business directly.",',
'      "Business owners: near-me ranking rewards complete, active profiles. Add real photos, keep hours current, collect reviews, and your profile competes for every nearby search."',
'    ],',
'    faq: [',
'      { q: "How do I rank higher in business near me results?", a: "Complete your profile: accurate location coordinates, current opening hours, real photos, products or services, and steady customer reviews. Verified businesses are prioritised." },',
'      { q: "Can I find businesses near me without sharing location?", a: "Yes. Browse city pages like Businesses in Lagos or Port Harcourt, or search with a city name instead of using device location." }',
'    ],',
'  },',
'};'
)
Write-NewFile "src\lib\guides-extra.ts" $g

# ---------- 2) About page (brand keywords + Organization schema) ----------
$a = @(
'import type { Metadata } from "next";',
'import { siteUrl } from "@/lib/seo";',
'import { ButtonLink, Card } from "@/components/ui";',
'',
'export const metadata: Metadata = {',
'  title: "About OrizzonSearch Business",',
'  description: "OrizzonSearch Business is an independent online business directory. Find businesses near you, browse by city and category, read reviews, and list your business to get discovered online.",',
'  alternates: { canonical: siteUrl("/about") },',
'};',
'',
'const orgLd = {',
'  "@context": "https://schema.org",',
'  "@type": "Organization",',
'  name: "OrizzonSearch Business",',
'  alternateName: "OrizzonSearch",',
'  url: siteUrl("/"),',
'  description: "Independent online business directory and local discovery platform.",',
'};',
'',
'export default function AboutPage() {',
'  return (',
'    <main className="mx-auto max-w-3xl px-4 py-10">',
'      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(orgLd) }} />',
'      <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">About OrizzonSearch Business</h1>',
'      <p className="mt-3 text-sm leading-7 text-navy-700">',
'        OrizzonSearch is an online business directory built for local discovery. Customers find businesses near them,',
'        browse by city, state and country, compare ratings and reviews, and contact businesses directly with one tap.',
'      </p>',
'      <p className="mt-3 text-sm leading-7 text-navy-700">',
'        Business owners create one rich profile with photos, opening hours, products and services. Published profiles',
'        appear in directory search, category pages, city pages and near-me results, and are submitted to search engines',
'        through the sitemap so customers can find them on Google and Bing too.',
'      </p>',
'      <Card className="mt-6 p-5">',
'        <h2 className="text-sm font-extrabold text-navy-900">What you can do on OrizzonSearch</h2>',
'        <ul className="mt-3 list-disc space-y-1.5 pl-5 text-sm text-navy-700">',
'          <li>Find businesses near me using device location, with ratings, reviews and directions.</li>',
'          <li>Browse the business directory by city, state, country or category.</li>',
'          <li>Read customer reviews and compare top rated, verified businesses.</li>',
'          <li>List your business and get discovered online with a one-time listing fee.</li>',
'        </ul>',
'      </Card>',
'      <p className="mt-6 rounded-lg bg-soft p-4 text-xs leading-5 text-navy-600">',
'        OrizzonSearch Business is an independent business discovery platform and is not affiliated with Google.',
'        Google Business Profile and Google Merchant Center are separate Google services.',
'      </p>',
'      <div className="mt-6 flex flex-wrap gap-2">',
'        <ButtonLink href="/dashboard/businesses">Add Your Business</ButtonLink>',
'        <ButtonLink href="/guides" variant="outlinePrimary">Read the Guides</ButtonLink>',
'        <ButtonLink href="/locations" variant="outline">Browse by City</ButtonLink>',
'      </div>',
'    </main>',
'  );',
'}'
)
Write-NewFile "src\app\(public)\about\page.tsx" $a

# ---------- 3) Near-me: real content + FAQ schema ----------
$nm = @(
'import type { Metadata } from "next";',
'import { faqJsonLd, siteUrl } from "@/lib/seo";',
'import { NearMeClient } from "./client";',
'',
'export const metadata: Metadata = {',
'  title: "Businesses Near Me - Find Local Businesses Nearby",',
'  description: "Find businesses near me right now: OrizzonSearch uses your device location to show the closest verified local businesses, with ratings, reviews, opening hours and directions. Browse by city if you prefer not to share location.",',
'  alternates: { canonical: siteUrl("/near-me") },',
'};',
'',
'const FAQ = [',
'  { q: "How do I find businesses near me?", a: "Allow location access on this page and OrizzonSearch ranks published businesses by distance from you, with ratings, reviews, opening hours and directions. You can also search by city name without sharing location." },',
'  { q: "Does OrizzonSearch track my location?", a: "No. Your browser asks permission each time, coordinates are used only to rank nearby results, and you can deny access and browse city pages instead." },',
'  { q: "Why are results different from Google Maps?", a: "OrizzonSearch is an independent business directory. Results come from published, approved listings on the platform, ranked by distance, verification and reviews." },',
'];',
'',
'export default function NearMe() {',
'  return (',
'    <>',
'      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqJsonLd(FAQ)) }} />',
'      <NearMeClient />',
'    </>',
'  );',
'}'
)
Write-NewFile "src\app\(public)\near-me\page.tsx" $nm -Overwrite

$nc = @(
'"use client";',
'',
'import Link from "next/link";',
'import { useRouter } from "next/navigation";',
'import { MapPin, Navigation, Search } from "lucide-react";',
'import { Button, Card } from "@/components/ui";',
'',
'const CITY_LINKS = [',
'  { href: "/discover/port-harcourt", label: "Businesses in Port Harcourt" },',
'  { href: "/discover/enugu", label: "Businesses in Enugu" },',
'  { href: "/discover/nigeria", label: "Business directory Nigeria" },',
'  { href: "/locations", label: "Browse all cities" },',
'  { href: "/discover", label: "Discover worldwide" },',
'];',
'',
'export function NearMeClient() {',
'  const router = useRouter();',
'  function useMyLocation() {',
'    if (!navigator.geolocation) { alert("Location is not available on this device."); return; }',
'    navigator.geolocation.getCurrentPosition(',
'      (p) => router.push(`/search?nearMeLat=${p.coords.latitude}&nearMeLng=${p.coords.longitude}&radiusKm=10`),',
'      () => alert("Location permission denied. You can search by city instead.")',
'    );',
'  }',
'  return (',
'    <main className="mx-auto max-w-3xl px-4 py-10">',
'      <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">Businesses near me</h1>',
'      <p className="mt-2 text-sm leading-6 text-navy-600">',
'        Find businesses near me right now. OrizzonSearch uses your device location - only with your permission - to',
'        show the closest published businesses with ratings, reviews, opening hours, phone numbers and directions.',
'      </p>',
'      <Card className="mt-6 p-6 text-center">',
'        <div className="flex flex-wrap items-center justify-center gap-3">',
'          <Button onClick={useMyLocation}><Navigation className="size-4" /> Use my location</Button>',
'          <Link href="/search"><Button variant="outline"><Search className="size-4" /> Search by city instead</Button></Link>',
'        </div>',
'        <p className="mt-3 text-xs text-navy-600">',
'          Your browser asks permission first. Coordinates are used only to rank nearby results - never stored or tracked.',
'        </p>',
'      </Card>',
'      <section className="mt-8">',
'        <h2 className="text-lg font-extrabold text-navy-900">How near-me search works</h2>',
'        <ol className="mt-3 list-decimal space-y-2 pl-5 text-sm leading-6 text-navy-700">',
'          <li>Allow location access. Your device shares coordinates with your permission.</li>',
'          <li>OrizzonSearch computes the distance to every published business location and filters by your chosen radius (1 to 50 km).</li>',
'          <li>Results are ranked by distance, then verification and reviews - with one-tap call, directions and website actions.</li>',
'        </ol>',
'      </section>',
'      <section className="mt-8">',
'        <h2 className="flex items-center gap-2 text-lg font-extrabold text-navy-900"><MapPin className="size-5 text-primary-600" /> Browse businesses by city</h2>',
'        <p className="mt-2 text-sm text-navy-600">Prefer not to share location? Browse the business directory by city and country:</p>',
'        <div className="mt-3 flex flex-wrap gap-2">',
'          {CITY_LINKS.map((c) => (',
'            <Link key={c.href} href={c.href} className="rounded-full bg-soft px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-primary-50">{c.label}</Link>',
'          ))}',
'        </div>',
'      </section>',
'      <section className="mt-8 space-y-4">',
'        <h2 className="text-lg font-extrabold text-navy-900">Frequently asked questions</h2>',
'        <div>',
'          <h3 className="text-sm font-bold text-navy-900">How do I find businesses near me?</h3>',
'          <p className="mt-1 text-sm leading-6 text-navy-700">Allow location access on this page and OrizzonSearch ranks published businesses by distance from you, with ratings, reviews, opening hours and directions. You can also search by city name without sharing location.</p>',
'        </div>',
'        <div>',
'          <h3 className="text-sm font-bold text-navy-900">Does OrizzonSearch track my location?</h3>',
'          <p className="mt-1 text-sm leading-6 text-navy-700">No. Your browser asks permission each time, coordinates are used only to rank nearby results, and you can deny access and browse city pages instead.</p>',
'        </div>',
'        <div>',
'          <h3 className="text-sm font-bold text-navy-900">Why are results different from Google Maps?</h3>',
'          <p className="mt-1 text-sm leading-6 text-navy-700">OrizzonSearch is an independent business directory. Results come from published, approved listings on the platform, ranked by distance, verification and reviews.</p>',
'        </div>',
'      </section>',
'      <section className="mt-8 rounded-xl border border-line bg-soft p-4">',
'        <h2 className="text-sm font-extrabold text-navy-900">Own a business?</h2>',
'        <p className="mt-1 text-sm text-navy-600">Near-me ranking rewards complete, active profiles. Add real photos, keep hours current and collect reviews.</p>',
'        <div className="mt-3 flex flex-wrap gap-2">',
'          <Link href="/dashboard/businesses" className="text-sm font-bold text-primary-700 hover:text-brand-700">Add your business</Link>',
'          <Link href="/guides/business-near-me" className="text-sm font-bold text-primary-700 hover:text-brand-700">How local ranking works</Link>',
'        </div>',
'      </section>',
'    </main>',
'  );',
'}'
)
Write-NewFile "src\app\(public)\near-me\client.tsx" $nc -Overwrite

# ---------- 4) Sitemap: about + new guides + category pages + city pages ----------
Patch-File "src\app\sitemap.xml\route.ts" @(
  @{ Name = "static: about + new guides"; Old = '    "/guides/business-near-me",'; New = ('    "/guides/business-near-me",' + "`n" + '    "/about",' + "`n" + '    "/guides/google-business-profile-alternative",' + "`n" + '    "/guides/add-business-to-google-maps",' + "`n" + '    "/guides/google-business-profile-not-showing",' + "`n" + '    "/guides/list-my-business-free",') },
  @{ Name = "category slug set"; Old = '  const validCountryCodes = new Set<string>();'; New = ('  const validCountryCodes = new Set<string>();' + "`n" + '  const categorySlugs = new Set<string>();') },
  @{ Name = "collect category slugs"; Old = '    add(`/${business.slug}`, business.updated_at ?? null);'; New = ('    add(`/${business.slug}`, business.updated_at ?? null);' + "`n" + '    if (business.category?.slug) categorySlugs.add(business.category.slug);') },
  @{ Name = "emit category pages"; Old = '  for (const place of PLACES) {'; New = ('  for (const slug of categorySlugs) add(`/categories/${slug}`);' + "`n`n" + '  for (const place of PLACES) {') },
  @{ Name = "loop with place meta"; Old = '  for (const [slug] of actualLocations) {'; New = '  for (const [slug, place] of actualLocations) {' },
  @{ Name = "emit city location pages"; Old = '      add(`/discover/${slug}`);'; New = ('      add(`/discover/${slug}`);' + "`n" + '      if (place.kind === "city") add(`/locations/${slug}`);') }
)

# ---------- 5) Homepage / default metadata ----------
Patch-File "src\app\layout.tsx" @(
  @{ Name = "default title"; Old = '    default: "OrizzonSearch Business | Discover Local Businesses Worldwide",'; New = '    default: "OrizzonSearch Business | Business Directory - Find Businesses Near You",' },
  @{ Name = "default description"; Old = '    "Discover businesses near you and worldwide. Find local services, shops, restaurants and professionals by city, state or country. Explore business profiles, reviews and contact details, or list your business to get discovered online.",'; New = '    "OrizzonSearch is an online business directory. Find businesses near you - shops, restaurants, services and professionals with reviews, hours and directions. List your business and get discovered online.",' },
  @{ Name = "OG + Twitter title"; Old = '    title: "OrizzonSearch Business | Discover Local Businesses Worldwide",'; New = '    title: "OrizzonSearch Business | Business Directory - Find Businesses Near You",' },
  @{ Name = "OG description"; Old = '    description: "Find businesses near you or anywhere in the world. Search local services, explore trusted business profiles and get discovered by customers.",'; New = '    description: "Online business directory. Find businesses near you, browse by city and category, read reviews and list your business.",' },
  @{ Name = "Twitter description"; Old = '    description: "Find businesses near you or anywhere in the world.",'; New = '    description: "Online business directory. Find businesses near you and list your business.",' }
)

# ---------- 6) Place metadata (all /discover/[slug] pages) ----------
Patch-File "src\lib\seo.ts" @(
  @{ Name = "place title"; Old = '  const title = `Discover Businesses in ${p.name}`;'; New = '  const title = `Discover Businesses in ${p.name} | Business Directory`;' },
  @{ Name = "place description: directory"; Old = 'browse verified local businesses, stores and services in'; New = 'browse the ${p.name} business directory - verified local businesses, stores and services in' },
  @{ Name = "place description: near you"; Old = 'phone numbers and directions on OrizzonSearch Business.'; New = 'phone numbers and directions. Find businesses near you in ${p.name} on OrizzonSearch Business.' }
)

# ---------- 7) Index page metadata ----------
Patch-File "src\app\(public)\top-businesses\page.tsx" @(
  @{ Name = "metadata"; Old = 'export const metadata: Metadata = { title: "Top Businesses" };'; New = 'export const metadata: Metadata = { title: "Top Rated & Verified Businesses", description: "Browse top rated and verified businesses on OrizzonSearch. Compare ratings, read customer reviews, view photos, opening hours, phone numbers and directions." };' }
)
Patch-File "src\app\(public)\categories\page.tsx" @(
  @{ Name = "metadata"; Old = 'export const metadata: Metadata = { title: "Categories" };'; New = 'export const metadata: Metadata = { title: "Business Categories - Browse the Directory", description: "Browse businesses by category: restaurants, shopping, health, real estate, technology, oil and gas, and more. Find verified local businesses in every industry on OrizzonSearch." };' }
)
Patch-File "src\app\(public)\locations\page.tsx" @(
  @{ Name = "title"; Old = '  title: "Browse Businesses by City",'; New = '  title: "Browse Businesses by City - Local Business Directory",' },
  @{ Name = "description"; Old = '"Discover verified local businesses city by city'; New = '"Local business directory by city: discover verified businesses city by city' }
)
Patch-File "src\app\(public)\discover\page.tsx" @(
  @{ Name = "description"; Old = '  description: "Discover published local businesses, shops and services by country, region and city on OrizzonSearch Business.",'; New = '  description: "Discover businesses worldwide by country, state and city. The OrizzonSearch business directory lists verified local shops, services and professionals with reviews, hours and directions.",' }
)

# ---------- 8) Guides: list new topics + merge extras ----------
Patch-File "src\app\(public)\guides\page.tsx" @(
  @{ Name = "LINKS: 4 new guides"; Old = '  ["business-near-me", "Business near me: how local ranking works"],'; New = ('  ["business-near-me", "Business near me: how local ranking works"],' + "`n" + '  ["google-business-profile-alternative", "Google Business Profile alternative: directory listing"],' + "`n" + '  ["add-business-to-google-maps", "How to add your business to Google Maps for free"],' + "`n" + '  ["google-business-profile-not-showing", "Google Business Profile not showing? Fix it and get found"],' + "`n" + '  ["list-my-business-free", "List my business online: business listing sites"],') }
)
Patch-File "src\app\(public)\guides\[slug]\page.tsx" @(
  @{ Name = "import extras"; Old = 'import { ButtonLink } from "@/components/ui";'; New = ('import { ButtonLink } from "@/components/ui";' + "`n" + 'import { EXTRA_TOPICS, GUIDE_BOOSTS } from "@/lib/guides-extra";') },
  @{ Name = "merge extras + boosts"; Old = 'export function generateStaticParams() { return Object.keys(TOPICS).map((slug) => ({ slug })); }'; New = ('Object.assign(TOPICS, EXTRA_TOPICS);' + "`n" + 'for (const [k, v] of Object.entries(GUIDE_BOOSTS)) {' + "`n" + '  const t = TOPICS[k];' + "`n" + '  if (t) { t.body.push(...v.body); t.faq.push(...v.faq); }' + "`n" + '}' + "`n" + 'export function generateStaticParams() { return Object.keys(TOPICS).map((slug) => ({ slug })); }') }
)

# ---------- 9) Footer: keyword blurb + Guides & Locations column ----------
Patch-File "src\components\layout\site-footer.tsx" @(
  @{ Name = "grid 5 cols"; Old = '      <div className="mx-auto grid max-w-7xl gap-8 px-4 py-10 sm:grid-cols-2 lg:grid-cols-4 lg:px-6">'; New = '      <div className="mx-auto grid max-w-7xl gap-8 px-4 py-10 sm:grid-cols-2 lg:grid-cols-5 lg:px-6">' },
  @{ Name = "brand blurb"; Old = '            Discover trusted local businesses, connect with them directly, and grow your own business presence.'; New = '            OrizzonSearch is an online business directory. Find businesses near you, browse by city or category, and list your business to get discovered online.' },
  @{ Name = "Guides & Locations column"; Old = ('      { href: "/following", label: "Following" },' + "`n" + '    ],' + "`n" + '  },' + "`n" + '];'); New = ('      { href: "/following", label: "Following" },' + "`n" + '    ],' + "`n" + '  },' + "`n" + '  {' + "`n" + '    title: "Guides & Locations",' + "`n" + '    links: [' + "`n" + '      { href: "/guides", label: "All Guides" },' + "`n" + '      { href: "/guides/google-business-profile-alternative", label: "Google Business Profile Alternative" },' + "`n" + '      { href: "/guides/business-near-me", label: "Business Near Me" },' + "`n" + '      { href: "/locations", label: "Browse by City" },' + "`n" + '      { href: "/discover", label: "Discover Worldwide" },' + "`n" + '      { href: "/about", label: "About OrizzonSearch" },' + "`n" + '    ],' + "`n" + '  },' + "`n" + '];') }
)

Write-Host "`nSEO keyword patch complete. Backups in $backupDir" -ForegroundColor Cyan
Write-Host "Next: npm run typecheck, npm run build, then commit + push." -ForegroundColor Cyan
