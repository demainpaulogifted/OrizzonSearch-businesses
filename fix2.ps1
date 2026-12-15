$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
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

# Finish the wizard: replace any remaining onSuccess(slug) call with a client redirect
$w = Join-Path (Get-Location) 'src/components/business/wizard/wizard.tsx'
$c = [IO.File]::ReadAllText($w)
$c = $c -replace 'onSuccess\(([^)]*)\)', 'window.location.assign(`/biz/$1?pending=1`)'
[IO.File]::WriteAllText($w, $c, $utf8); Write-Host 'patched wizard onSuccess calls'

# Public profile: admin preview + share crash
Lit 'src/app/(public)/biz/[slug]/page.tsx' 'import { getCurrentUser } from "@/lib/auth/guards";' 'import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";'
Lit 'src/app/(public)/biz/[slug]/page.tsx' 'import { Badge, ButtonLink, Card, Stars } from "@/components/ui";' @'
import { Badge, ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { ShareButton } from "./share-button";
'@
Splice 'src/app/(public)/biz/[slug]/page.tsx' '  const \{ data: b \} = await supabase[\s\S]*?(?=  const loc = )' @'
  const isAdmin = await getIsAdmin(user);
  const { data: published } = await supabase
    .from("businesses")
    .select(`
      id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
      verification_status, moderation_status, publication_status, meta_description,
      category:business_categories(id, name, slug),
      primary_location:business_locations!inner(id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude),
      keywords:business_keywords(keyword),
      hours:operating_hours(weekday, opens_at, closes_at, is_closed),
      social:social_links(platform, url)
    `)
    .eq("slug", slug)
    .eq("primary_location.is_primary", true)
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved")
    .maybeSingle();
  let b = published;
  let previewMode: "admin" | "owner" | null = null;
  if (!b && user) {
    const { data: visible } = await supabase.from("businesses").select("id, owner_id").eq("slug", slug).maybeSingle();
    if (visible && (visible.owner_id === user.id || isAdmin)) {
      const { data: full } = await supabase
        .from("businesses")
        .select(`
          id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
          verification_status, moderation_status, publication_status, meta_description,
          category:business_categories(id, name, slug),
          locations:business_locations(id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude, is_primary),
          keywords:business_keywords(keyword),
          hours:operating_hours(weekday, opens_at, closes_at, is_closed),
          social:social_links(platform, url)
        `)
        .eq("id", visible.id).maybeSingle();
      if (full) {
        const locs = (full.locations as any[]) ?? [];
        const primary = locs.find((l) => l.is_primary) ?? locs[0] ?? null;
        b = { ...full, primary_location: primary ? [primary] : [] } as any;
        previewMode = visible.owner_id === user.id ? "owner" : "admin";
      }
    }
  }
  if (!b) notFound();
  if ((b.publication_status !== "published" || b.moderation_status !== "approved") && !previewMode) notFound();

'@
Splice 'src/app/(public)/biz/[slug]/page.tsx' '      \{pendingMode && \([\s\S]*?\n      \)\}' @'
      {previewMode && (
        <div className="border-b border-accent-400/40 bg-accent-400/15 px-4 py-2 text-center text-sm text-navy-700">
          {previewMode === "admin" ? "Admin preview - this business is not publicly visible yet." : "Preview mode - your business is pending admin review and is not publicly visible yet."}
        </div>
      )}
'@
Lit 'src/app/(public)/biz/[slug]/page.tsx' @'
  // Record view (privacy-preserving; no IP persisted)
  await recordEvent({
'@ @'
  // Record view (privacy-preserving; no IP persisted). Previews are not counted.
  if (!previewMode) await recordEvent({
'@
Lit 'src/app/(public)/biz/[slug]/page.tsx' @'
                <button onClick={() => navigator.clipboard?.writeText(siteUrl(`/biz/${b.slug}`))} className={buttonClasses("outline", "sm")}>
                  <Share2 className="size-4" /> Share
                </button>
'@ '                <ShareButton slug={b.slug} />'
Lit 'src/app/(public)/biz/[slug]/page.tsx' '  Phone, Share2, Star, UserPlus,' '  Phone, Star, UserPlus,'
Splice 'src/app/(public)/biz/[slug]/page.tsx' '\nfunction buttonClasses\(variant: "primary" \| "outline", size: "sm", className\?: string\) \{[\s\S]*?\n\}\n' "`n"
Splice 'src/app/(public)/biz/[slug]/page.tsx' '  const \{ pending \} = await searchParams;\r?\n' ''
Splice 'src/app/(public)/biz/[slug]/page.tsx' '  searchParams: Promise<\{ pending\?: string \}>;\r?\n' ''
Lit 'src/app/(public)/biz/[slug]/page.tsx' '  params, searchParams,' '  params,'

# Search: approved reviews only + remove require()
Lit 'src/lib/search/actions.ts' 'import { clampRadius } from "@/lib/geo";' 'import { clampRadius, haversineKm } from "@/lib/geo";'
Splice 'src/lib/search/actions.ts' '      const \{ haversineKm \} = require\("@/lib/geo"\);\r?\n' ''
Lit 'src/lib/search/actions.ts' 'reviews?: { rating: number }[];' 'reviews?: { rating: number; moderation_status?: string }[];'
Lit 'src/lib/search/actions.ts' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number" && x.moderation_status === "approved");'

# Admin review page: service client after server guard
Lit 'src/app/(admin)/admin/businesses/page.tsx' "import { createClient } from '@/lib/supabase/server';" @'
import { requireAdmin } from '@/lib/auth/guards';
import { createAdminClient } from '@/lib/supabase/admin';
'@
Lit 'src/app/(admin)/admin/businesses/page.tsx' @'
export default async function AdminBusinessesPage() {
  const supabase = await createClient();
'@ @'
export default async function AdminBusinessesPage() {
  await requireAdmin();
  let supabase: any;
  try { supabase = createAdminClient(); }
  catch { return <div className="rounded-xl border border-red-200 bg-red-50 p-5 text-red-800">SUPABASE_SERVICE_ROLE_KEY is not configured on the server.</div>; }
'@

# Fix broken migration 18 apostrophe (fresh installs)
Lit 'supabase/migrations/20261215000018_paid_business_submissions.sql' "('CI','Cote d'Ivoire','XOF','+225')," "('CI','Cote d''Ivoire','XOF','+225'),"

Write-Host 'Patches done. Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
git add -A
git commit -m 'Fix submission wizard, admin allowlist auth, draft restore, preview, search'
git push -u origin fix/production-functionality
Write-Host 'DONE - pushed branch fix/production-functionality.'