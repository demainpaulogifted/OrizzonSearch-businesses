$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
# discard the half-applied patches from the failed run, start clean
git checkout -- src supabase
git checkout -B fix/production-functionality
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Put($path, $text) {
  $p = Join-Path (Get-Location) $path; $d = Split-Path $p -Parent
  if ($d) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [IO.File]::WriteAllText($p, $text, $utf8); Write-Host "wrote   $path"
}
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

# Add Business page: remove the server->client function prop (the actual crash)
Put 'src/app/(dashboard)/dashboard/businesses/new/page.tsx' @'
import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ensureDraft, loadDraft } from "@/lib/business/actions";
import { SubmissionWizard } from "@/components/business/wizard/wizard";

export const metadata: Metadata = { title: "Add a business" };

export default async function NewBusinessPage({ searchParams }: { searchParams: Promise<{ draft?: string }> }) {
  await requireUser("/dashboard/businesses/new");
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories").select("id,name").eq("is_active", true).order("sort_order");
  const { draft } = await searchParams;
  const draftId = await ensureDraft(draft ?? null);
  const initial = await loadDraft(draftId);
  return (
    <div className="space-y-3">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Add a business</h1>
        <p className="text-sm text-navy-600">Step-by-step submission. Draft saves automatically.</p>
      </div>
      <SubmissionWizard
        draftId={draftId}
        categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))}
        initialPayload={initial}
      />
    </div>
  );
}
'@

Put 'src/app/(public)/biz/[slug]/share-button.tsx' @'
"use client";
import { Share2 } from "lucide-react";
import { buttonClasses } from "@/components/ui";
export function ShareButton({ slug }: { slug: string }) {
  return (
    <button type="button" className={buttonClasses("outline", "sm")}
      onClick={() => {
        const url = `${window.location.origin}/biz/${slug}`;
        if (navigator.share) { navigator.share({ url }).catch(() => navigator.clipboard?.writeText(url)); }
        else { navigator.clipboard?.writeText(url); }
      }}>
      <Share2 className="size-4" /> Share
    </button>
  );
}
'@

Lit 'src/components/layout/site-header.tsx' '<MobileHeaderActions user={headerUser} />' '<MobileHeaderActions user={headerUser} isAdmin={isAdmin} />'
Lit 'src/components/layout/header-client.tsx' 'export function MobileHeaderActions({ user }: { user: HeaderUser }) {' 'export function MobileHeaderActions({ user, isAdmin = false }: { user: HeaderUser; isAdmin?: boolean }) {'
Lit 'src/components/layout/header-client.tsx' @'
              { href: "/account", label: "My Account" },
              { href: "/dashboard", label: "Business Workspace" },
            ].map((l) => (
'@ @'
              { href: "/account", label: "My Account" },
              { href: "/dashboard", label: "Business Workspace" },
              ...(isAdmin ? [{ href: "/admin", label: "Admin Dashboard" }] : []),
            ].map((l) => (
'@

Lit 'src/lib/admin/actions.ts' "'use server';" @'
'use server';
import { getCurrentUser, isAllowlistedAdmin, ensureSuperAdmin } from '@/lib/auth/guards';
'@
Splice 'src/lib/admin/actions.ts' 'async function requireAdmin\([\s\S]*?\n\}' @'
async function requireAdmin(requiredRoles?: AdminRole[]): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect('/login');
  if (isAllowlistedAdmin(user)) await ensureSuperAdmin(user);
  const supabase = await createClient();
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  let roles = (userRoles?.map(r => r.role) || []) as AdminRole[];
  if (roles.length === 0 && isAllowlistedAdmin(user)) roles = ['super_admin'];
  if (roles.length === 0) redirect('/');
  if (requiredRoles && !requiredRoles.some(r => roles.includes(r))) redirect('/admin');
  return user.id;
}
'@

Lit 'src/lib/business/actions.ts' 'import { createClient } from "@/lib/supabase/server";' @'
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
'@
Splice 'src/lib/business/actions.ts' 'export async function checkSlugAvailability\([\s\S]*?\n\}' @'
export async function checkSlugAvailability(slug: string): Promise<{ available: boolean; suggested?: string }> {
  if (!isValidSlug(slug)) return { available: false };
  const supabase = createAdminClient();
  const { data } = await supabase.from("businesses").select("id").eq("slug", slug).maybeSingle();
  if (!data) return { available: true };
  let n = 2;
  while (n < 100) {
    const candidate = `${slug}-${n}`;
    const { data: other } = await supabase.from("businesses").select("id").eq("slug", candidate).maybeSingle();
    if (!other) return { available: false, suggested: candidate };
    n++;
  }
  return { available: false };
}
'@
Splice 'src/lib/business/actions.ts' 'export async function loadDraft\([\s\S]*?\n\}' @'
export async function loadDraft(draftId: string | null): Promise<Record<string, unknown> | null> {
  if (!draftId) return null;
  const supabase = await createClient();
  const { data } = await supabase.from("submission_drafts").select("payload").eq("id", draftId).maybeSingle();
  const payload = data?.payload;
  if (!payload) return null;
  if (typeof payload === "string") { try { return JSON.parse(payload); } catch { return null; } }
  return payload as Record<string, unknown>;
}
'@
Splice 'src/lib/business/actions.ts' 'export async function ensureDraft\([\s\S]*?\n\}' @'
export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();
  const id = draftId || randomUUID();
  await supabase.from("submission_drafts").upsert({ id, owner_id: user.id, payload: {} }, { onConflict: "id", ignoreDuplicates: true });
  return id;
}
'@

# Wizard: drop the onSuccess prop and redirect on the client instead
Splice 'src/components/business/wizard/wizard.tsx' ',\s*onSuccess\s*\}' ' }'
Splice 'src/components/business/wizard/wizard.tsx' '[ \t]*onSuccess: \(slug: string\) => void;\r?\n' ''
Splice 'src/components/business/wizard/wizard.tsx' 'onSuccess\(\s*paymentUrl\s*\)' 'window.location.assign(paymentUrl)'
Splice 'src/components/business/wizard/wizard.tsx' 'onSuccess\(\s*r\.slug\s*\)' 'window.location.assign(`/biz/${r.slug}?pending=1`)'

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

Lit 'src/lib/search/actions.ts' 'import { clampRadius } from "@/lib/geo";' 'import { clampRadius, haversineKm } from "@/lib/geo";'
Splice 'src/lib/search/actions.ts' '      const \{ haversineKm \} = require\("@/lib/geo"\);\r?\n' ''
Lit 'src/lib/search/actions.ts' 'reviews?: { rating: number }[];' 'reviews?: { rating: number; moderation_status?: string }[];'
Lit 'src/lib/search/actions.ts' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number" && x.moderation_status === "approved");'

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