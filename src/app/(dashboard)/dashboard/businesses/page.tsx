import type { Metadata } from "next";
import Link from "next/link";
import { PlusCircle, ExternalLink } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, Badge } from "@/components/ui";
import { CompletePaymentButton } from "./complete-payment-button";

export const metadata: Metadata = { title: "My Businesses" };

const PAYMENT_BANNERS: Record<string, { tone: "success" | "accent" | "danger"; text: string }> = {
  received: { tone: "success", text: "Payment verified. Your business has been submitted for admin review." },
  processing: { tone: "accent", text: "Your payment is being confirmed. This page will reflect the verified status." },
  "not-completed": { tone: "accent", text: "Payment was not completed. You can restart checkout from your business below." },
  "not-verified": { tone: "danger", text: "We could not verify that payment with Flutterwave. If you were charged, contact support before retrying." },
  "verification-error": { tone: "danger", text: "Payment verification hit a temporary error. Please refresh or contact support if you were charged." },
};

export default async function MyBusinessesPage({ searchParams }: { searchParams: Promise<{ payment?: string }> }) {
  const user = await requireUser("/dashboard/businesses");
  const { payment } = await searchParams;
  const banner = payment ? PAYMENT_BANNERS[payment] : undefined;
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("id,name,slug,submission_status,verification_status,moderation_status,publication_status,created_at,logo_url,rejection_reason")
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });
  const { data: locations } = await supabase.from("business_locations").select("id,business_id,city,country_code");
  const locsByBiz = new Map<string, number>();
  (locations ?? []).forEach((l) => { locsByBiz.set(l.business_id, (locsByBiz.get(l.business_id) ?? 0) + 1); });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">{businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}</p>
        </div>
        <ButtonLink href="/dashboard/businesses/new"><PlusCircle className="size-4" /> Add a business</ButtonLink>
      </div>

      {banner && (
        <div role="status" className={banner.tone === "success" ? "rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800" : banner.tone === "danger" ? "rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-700" : "rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm text-amber-800"}>
          {banner.text}
        </div>
      )}

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">Submit your first business to appear on OrizzonSearch Business.</p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b) => {
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          const awaitingPayment = b.submission_status === "payment_pending";
          const inReview = b.submission_status === "submitted" && b.moderation_status === "pending_review";
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? (<img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />) : (<span className="text-lg font-bold">{b.name.charAt(0)}</span>)}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">{locsByBiz.get(b.id) ?? 0} location{(locsByBiz.get(b.id) ?? 0) === 1 ? "" : "s"}</p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    {awaitingPayment && <Badge tone="accent">payment pending</Badge>}
                    {inReview && <Badge tone="primary">in review</Badge>}
                    <Badge tone={b.moderation_status === "approved" ? "success" : b.moderation_status === "rejected" ? "danger" : "accent"}>{b.moderation_status.replaceAll("_", " ")}</Badge>
                    <Badge tone={published ? "success" : "neutral"}>{published ? "live" : "not published"}</Badge>
                  </div>
                  {b.moderation_status === "rejected" && b.rejection_reason && (
                    <div className="mt-3 rounded-lg border border-red-200 bg-red-50 p-3">
                      <p className="text-xs font-bold text-red-800">Reason for rejection</p>
                      <p className="mt-1 text-sm text-red-700">{b.rejection_reason}</p>
                    </div>
                  )}
                </div>
              </div>
              <div className="flex flex-wrap items-center gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">Manage</ButtonLink>
                <ButtonLink href={`/dashboard/businesses/${b.id}/plans`} size="sm">Plans</ButtonLink>
                {awaitingPayment && <CompletePaymentButton businessId={b.id} />}
                {published && (
                  <Link href={`/biz/${b.slug}`} className="inline-flex h-9 items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft"><ExternalLink className="size-4" /> View live</Link>
                )}
              </div>
            </Card>
          );
        })}
      </div>
    </div>
  );
}