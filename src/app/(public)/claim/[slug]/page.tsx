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