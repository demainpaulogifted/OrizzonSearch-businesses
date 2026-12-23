# Apply-ClaimFlow.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }
function Write-Utf8([string]$Path, [string]$Content) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $Path" -ForegroundColor Green
}

# ---------- 1) Quiet ClaimCta ----------
$cta = @'
import Link from "next/link";

export function ClaimCta({ slug, claimStatus }: { slug: string; claimStatus: string | null }) {
  if (claimStatus === "claimed" || claimStatus === "verified") return null;
  return (
    <p className="text-xs text-navy-500">
      Own this business?{" "}
      <Link href={`/claim/${slug}`} className="font-medium text-primary-700 underline underline-offset-2 hover:text-primary-600">
        Claim this listing
      </Link>
    </p>
  );
}
'@
Write-Utf8 "src/components/profile/claim-cta.tsx" $cta

# ---------- 2) page.tsx: remove big banner, put quiet link in Contact cards ----------
$pagePath = "src/app/(public)/[slug]/page.tsx"
$page = [System.IO.File]::ReadAllText($pagePath)
if ($page.Contains('pt-3"><ClaimCta')) {
  Write-Host "  page.tsx already patched" -ForegroundColor Yellow
} else {
  $banner = '          {!claimed && <ClaimCta slug={b.slug} claimStatus={b.claim_status ?? null} />}'
  if (-not $page.Contains($banner)) { throw "Top banner line not found - paste page.tsx here." }
  $page = $page.Replace($banner, "")
  $anchor = '<ContactCard {...contactProps} />'
  $count = ([regex]::Matches($page, [regex]::Escape($anchor))).Count
  if ($count -ne 2) { throw "Expected 2 ContactCard placements, found $count - stop." }
  $nl = [Environment]::NewLine
  $withClaim = $anchor + $nl + '            {!claimed && <div className="mt-3 border-t border-line pt-3"><ClaimCta slug={b.slug} claimStatus={b.claim_status ?? null} /></div>}'
  $page = $page.Replace($anchor, $withClaim)
  Write-Utf8 $pagePath $page
}

# ---------- 3) Claim page ----------
$claimPage = @'
import type { Metadata } from "next";
import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { ShieldCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { Card, buttonClasses } from "@/components/ui";
import { submitClaim } from "./actions";

export const metadata: Metadata = { title: "Claim this business", robots: { index: false } };

export default async function ClaimPage({
  params, searchParams,
}: { params: Promise<{ slug: string }>; searchParams: Promise<{ submitted?: string; error?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const user = await getCurrentUser();
  if (!user) redirect(`/login?next=/claim/${slug}`);

  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses")
    .select("id,name,slug,claim_status,category:business_categories(name)")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved")
    .maybeSingle();
  if (!b) notFound();

  const { data: mine } = await supabase
    .from("business_claims").select("id,status,created_at,reviewed_at,admin_notes")
    .eq("business_id", b.id).eq("claimant_id", user.id)
    .order("created_at", { ascending: false }).limit(1);
  const latest = ((mine ?? []) as any[])[0] ?? null;
  const alreadyClaimed = b.claim_status === "claimed" || b.claim_status === "verified";
  const cooldown = latest?.status === "rejected" && latest.reviewed_at &&
    (Date.now() - new Date(latest.reviewed_at).getTime()) < 30 * 24 * 60 * 60 * 1000;

  return (
    <div className="mx-auto max-w-2xl px-4 py-10">
      <Link href={`/${b.slug}`} className="text-xs font-semibold text-primary-700 hover:underline">Back to listing</Link>
      <h1 className="mt-2 text-2xl font-extrabold text-navy-900">Claim {b.name}</h1>
      <p className="mt-1 text-sm text-navy-600">
        Tell us how you are connected to this business. Our team reviews every claim before the listing is marked as claimed.
      </p>

      <div className="mt-4 flex items-start gap-2 rounded-xl bg-soft p-4 text-xs leading-5 text-navy-600">
        <ShieldCheck className="mt-0.5 size-4 shrink-0 text-primary-600" />
        <p>Claiming confirms you manage this listing. Verification is a separate review and is never automatic. False claims may lead to account suspension.</p>
      </div>

      {sp.submitted && (
        <Card className="mt-4 border-emerald-200 bg-emerald-50 p-4 text-sm text-emerald-800">
          Claim submitted. It is now under review - we will contact you at the email you provided.
        </Card>
      )}
      {sp.error && (
        <Card className="mt-4 border-red-200 bg-red-50 p-4 text-sm text-red-700">{sp.error}</Card>
      )}

      {alreadyClaimed ? (
        <Card className="mt-6 p-5 text-sm text-navy-700">This listing has already been claimed by its owner.</Card>
      ) : latest?.status === "pending" ? (
        <Card className="mt-6 p-5 text-sm text-navy-700">
          You already have a claim under review for this business (submitted {new Date(latest.created_at).toLocaleDateString()}). Please wait for our decision.
        </Card>
      ) : cooldown ? (
        <Card className="mt-6 p-5 text-sm text-navy-700">
          Your previous claim was declined{latest.admin_notes ? `: ${latest.admin_notes}` : "."} You can submit a new claim 30 days after the decision.
        </Card>
      ) : (
        <Card className="mt-6 p-5">
          <form action={submitClaim} className="space-y-4">
            <input type="hidden" name="slug" value={b.slug} />
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Your role</label>
              <select name="role" required className="w-full rounded-lg border border-line bg-white px-3 py-2 text-sm text-navy-900">
                <option value="owner">Owner</option>
                <option value="manager">Manager</option>
                <option value="authorized_rep">Authorized representative</option>
              </select>
            </div>
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Full name</label>
              <input name="contact_name" required minLength={2} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-bold text-navy-900">Email</label>
                <input name="contact_email" type="email" required defaultValue={user.email ?? ""} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
              </div>
              <div>
                <label className="mb-1 block text-xs font-bold text-navy-900">Phone</label>
                <input name="contact_phone" className="w-full rounded-lg border border-line px-3 py-2 text-sm" placeholder="+234..." />
              </div>
            </div>
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">How can we verify you? (min 30 characters)</label>
              <textarea name="proof" required minLength={30} rows={4} className="w-full rounded-lg border border-line px-3 py-2 text-sm"
                placeholder="Example: I am the owner. You can verify via the official email on our website, or call the business line and ask for me." />
            </div>
            <button type="submit" className={buttonClasses("primary", "md", "w-full")}>Submit claim for review</button>
          </form>
        </Card>
      )}
    </div>
  );
}
'@
Write-Utf8 "src/app/(public)/claim/[slug]/page.tsx" $claimPage

# ---------- 4) Claim server action ----------
$claimAction = @'
"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";

export async function submitClaim(formData: FormData) {
  const slug = String(formData.get("slug") ?? "");
  const back = `/claim/${slug}`;
  const fail = (msg: string) => redirect(`${back}?error=${encodeURIComponent(msg)}`);

  const user = await getCurrentUser();
  if (!user) redirect(`/login?next=${back}`);

  const role = String(formData.get("role") ?? "");
  const contactName = String(formData.get("contact_name") ?? "").trim();
  const contactEmail = String(formData.get("contact_email") ?? "").trim();
  const contactPhone = String(formData.get("contact_phone") ?? "").trim();
  const proof = String(formData.get("proof") ?? "").trim();

  if (!["owner", "manager", "authorized_rep"].includes(role)) fail("Select your role.");
  if (contactName.length < 2) fail("Enter your full name.");
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(contactEmail)) fail("Enter a valid email.");
  if (proof.length < 30) fail("Please explain how you are connected to this business (at least 30 characters).");

  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses").select("id,claim_status")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved")
    .maybeSingle();
  if (!b) fail("Business not found.");
  if (b.claim_status === "claimed" || b.claim_status === "verified") fail("This listing has already been claimed.");

  const { data: existing } = await supabase
    .from("business_claims").select("id,status,created_at,reviewed_at")
    .eq("business_id", b.id).eq("claimant_id", user.id)
    .order("created_at", { ascending: false }).limit(1);
  const latest = ((existing ?? []) as any[])[0];
  if (latest?.status === "pending") fail("You already have a claim under review for this business.");
  if (latest?.status === "rejected" && latest.reviewed_at &&
      Date.now() - new Date(latest.reviewed_at).getTime() < 30 * 24 * 60 * 60 * 1000) {
    fail("Your previous claim was declined. You can try again after 30 days.");
  }

  const { error } = await supabase.from("business_claims").insert({
    business_id: b.id, claimant_id: user.id, role,
    contact_name: contactName, contact_email: contactEmail,
    contact_phone: contactPhone || null, proof,
  });
  if (error) fail("Could not submit your claim. Please try again.");

  revalidatePath(back);
  redirect(`${back}?submitted=1`);
}
'@
Write-Utf8 "src/app/(public)/claim/[slug]/actions.ts" $claimAction

# ---------- 5) Admin claims review ----------
$adminPage = @'
import Link from "next/link";
import { redirect } from "next/navigation";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { createAdminClient } from "@/lib/supabase/admin";
import { Card, buttonClasses } from "@/components/ui";
import { approveClaim, rejectClaim } from "./actions";

export default async function AdminClaimsPage() {
  const user = await getCurrentUser();
  if (!(await getIsAdmin(user))) redirect("/");
  const admin = createAdminClient();
  const { data } = await admin
    .from("business_claims")
    .select("id,role,contact_name,contact_email,contact_phone,proof,status,created_at,admin_notes,business:businesses(id,name,slug)")
    .order("created_at", { ascending: false }).limit(100);
  const claims = (data ?? []) as any[];
  const pending = claims.filter((c) => c.status === "pending");
  const reviewed = claims.filter((c) => c.status !== "pending");

  return (
    <div className="mx-auto max-w-4xl px-4 py-8">
      <h1 className="text-xl font-extrabold text-navy-900">Business claims</h1>
      <p className="mt-1 text-xs text-navy-600">
        Approving marks a listing as claimed only. Verification and moderation remain separate reviews.
      </p>

      <h2 className="mt-6 mb-3 text-sm font-extrabold text-navy-900">Pending ({pending.length})</h2>
      {pending.length === 0 && <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No pending claims.</p>}
      <div className="space-y-3">
        {pending.map((c) => (
          <Card key={c.id} className="p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Link href={`/${c.business?.slug}`} className="text-sm font-bold text-primary-700 hover:underline">{c.business?.name}</Link>
              <span className="text-xs text-navy-500">{new Date(c.created_at).toLocaleDateString()}</span>
            </div>
            <p className="mt-1 text-xs text-navy-600">
              {c.contact_name} - {c.role} - {c.contact_email}{c.contact_phone ? ` - ${c.contact_phone}` : ""}
            </p>
            <p className="mt-2 whitespace-pre-line rounded-lg bg-soft p-3 text-sm text-navy-700">{c.proof}</p>
            <div className="mt-3 flex flex-wrap items-center gap-2">
              <form action={approveClaim}>
                <input type="hidden" name="claim_id" value={c.id} />
                <button className={buttonClasses("primary", "sm")}>Approve claim</button>
              </form>
              <form action={rejectClaim} className="flex items-center gap-2">
                <input type="hidden" name="claim_id" value={c.id} />
                <input name="admin_notes" placeholder="Reason (optional)" className="rounded-lg border border-line px-2 py-1.5 text-xs" />
                <button className={buttonClasses("outlinePrimary", "sm")}>Reject</button>
              </form>
            </div>
          </Card>
        ))}
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">History ({reviewed.length})</h2>
      <div className="space-y-2">
        {reviewed.map((c) => (
          <Card key={c.id} className="flex flex-wrap items-center justify-between gap-2 p-3 text-xs text-navy-600">
            <span className="font-semibold text-navy-900">{c.business?.name}</span>
            <span>{c.contact_name} - {c.contact_email}</span>
            <span className={c.status === "approved" ? "font-bold text-emerald-700" : "font-bold text-red-600"}>{c.status}</span>
          </Card>
        ))}
      </div>
    </div>
  );
}
'@
Write-Utf8 "src/app/(admin)/admin/claims/page.tsx" $adminPage

$adminAction = @'
"use server";

import { revalidatePath } from "next/cache";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { createAdminClient } from "@/lib/supabase/admin";

async function requireAdmin() {
  const user = await getCurrentUser();
  if (!(await getIsAdmin(user))) throw new Error("Forbidden");
  return user;
}

export async function approveClaim(formData: FormData) {
  const user = await requireAdmin();
  const id = String(formData.get("claim_id") ?? "");
  const admin = createAdminClient();
  const { data: claim } = await admin.from("business_claims").select("id,business_id,status").eq("id", id).maybeSingle();
  if (!claim || claim.status !== "pending") { revalidatePath("/admin/claims"); return; }
  await admin.from("business_claims")
    .update({ status: "approved", reviewed_at: new Date().toISOString(), reviewed_by: user.id })
    .eq("id", id);
  await admin.from("businesses").update({ claim_status: "claimed" }).eq("id", claim.business_id);
  revalidatePath("/admin/claims");
}

export async function rejectClaim(formData: FormData) {
  const user = await requireAdmin();
  const id = String(formData.get("claim_id") ?? "");
  const notes = String(formData.get("admin_notes") ?? "").trim() || null;
  const admin = createAdminClient();
  await admin.from("business_claims")
    .update({ status: "rejected", admin_notes: notes, reviewed_at: new Date().toISOString(), reviewed_by: user.id })
    .eq("id", id).eq("status", "pending");
  revalidatePath("/admin/claims");
}
'@
Write-Utf8 "src/app/(admin)/admin/claims/actions.ts" $adminAction

# ---------- 6) Migration ----------
$sql = @'
-- Business claims: pending -> admin review -> approved/rejected. Claiming is NOT verification.
create table if not exists public.business_claims (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  claimant_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','manager','authorized_rep')),
  contact_name text not null,
  contact_email text not null,
  contact_phone text,
  proof text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  admin_notes text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id)
);
create index if not exists business_claims_business_idx on public.business_claims(business_id);
create index if not exists business_claims_status_idx on public.business_claims(status);
create unique index if not exists business_claims_one_pending_per_user
  on public.business_claims(business_id, claimant_id) where status = 'pending';

alter table public.business_claims enable row level security;
drop policy if exists "claims_insert_own" on public.business_claims;
create policy "claims_insert_own" on public.business_claims
  for insert to authenticated with check (claimant_id = auth.uid());
drop policy if exists "claims_select_own" on public.business_claims;
create policy "claims_select_own" on public.business_claims
  for select to authenticated using (claimant_id = auth.uid());
'@
Write-Utf8 "supabase/migrations/20261224_business_claims.sql" $sql

Write-Host "`nDONE. Next:" -ForegroundColor Cyan
Write-Host "  1. Run supabase/migrations/20261224_business_claims.sql in Supabase SQL Editor"
Write-Host "  2. npm run dev -> test /claim/fairtex-nigeria-limited (login required)"
Write-Host "  3. Review at /admin/claims (your admin email)"
Write-Host "  4. npx tsc --noEmit ; git add -A ; git commit -m 'feat(claims): controlled claim flow + quiet CTA' ; git push origin main"