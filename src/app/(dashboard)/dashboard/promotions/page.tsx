import type { Metadata } from "next";
import Link from "next/link";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export const metadata: Metadata = { title: "Promotions" };

export default async function PromotionsPage() {
  const user = await requireUser("/dashboard/promotions");
  const supabase = await createClient();
  const db = supabase as any;

  const { data: business } = await db.from("businesses")
    .select("id,name").eq("owner_id", user.id).limit(1).maybeSingle();

  const { data: locations } = business
    ? await db.from("business_locations").select("id").eq("business_id", business.id)
    : { data: [] };

  let entitled = false;
  for (const location of locations ?? []) {
    const { data } = await db.rpc("location_has_entitlement", {
      loc_id: location.id,
      entitlement_key: "promotional_tools",
    });
    if (data === true) {
      entitled = true;
      break;
    }
  }

  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <Card className="p-6 md:p-8">
        <p className="text-xs font-bold uppercase tracking-wide text-primary-700">
          {entitled ? "Entitlement active" : "Growth plan feature"}
        </p>
        <h1 className="mt-2 text-2xl font-extrabold text-navy-900">Business Promotions</h1>
        {entitled ? (
          <>
            <p className="mt-3 text-sm leading-6 text-navy-600">
              Your subscription grants the promotional_tools entitlement.
              Campaign creation and campaign payment workflows are not yet available in this release.
            </p>
            <p className="mt-2 text-sm text-navy-600">
              Your paid entitlement remains attached to the locations selected for your subscription.
            </p>
          </>
        ) : (
          <>
            <p className="mt-3 text-sm leading-6 text-navy-600">
              Promotional tools require an active subscription that grants the promotional_tools entitlement.
            </p>
            <p className="mt-2 text-sm text-navy-600">Your current subscription does not grant access.</p>
          </>
        )}
        <Link href={business ? `/dashboard/businesses/${business.id}/plans` : "/dashboard/businesses"}
          className="mt-5 inline-flex rounded-lg bg-brand-600 px-4 py-2.5 text-sm font-semibold text-white">
          View business plans
        </Link>
      </Card>
    </div>
  );
}
