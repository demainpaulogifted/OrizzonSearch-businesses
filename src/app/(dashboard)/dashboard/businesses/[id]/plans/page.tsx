import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, Check, Zap } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";
import { PlanSelector } from "./plan-selector";

export const metadata: Metadata = { title: "Business plans" };

export default async function PlansPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();

  const { data: b } = await supabase
    .from("businesses").select("*").eq("id", id).eq("owner_id", user.id).single();
  if (!b) notFound();

  const { data: locs } = await supabase
    .from("business_locations")
    .select(`
      id, name, city, country_code, moderation_status,
      subscription_locations(
        subscription_id,
        subscriptions(id, status, expires_at, plan_id, business_plans(tier, name))
      )
    `)
    .eq("business_id", id);

  const { data: plans } = await supabase
    .from("business_plans").select("*").eq("country_code", "NG").eq("is_active", true).order("price_amount");

  const { data: subs } = await supabase
    .from("subscriptions").select("*").eq("owner_id", user.id).in("status", ["active","trial","pending_payment"]);

  return (
    <div className="space-y-4">
      <Link href="/dashboard/businesses" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> All businesses
      </Link>
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">{b.name} â€” Plans</h1>
        <p className="text-sm text-navy-600">
          Select locations and choose a plan. Paid features activate after payment verification in Phase 4.
        </p>
      </div>

      <Card className="p-5">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Your locations</h2>
        <div className="space-y-2">
          {(locs ?? []).map((l: any) => {
            const activeSub = (l.subscription_locations ?? [])
              .map((sl: any) => sl.subscriptions)
              .find((s: any) => ["active","trial"].includes(s?.status));
            const plan = activeSub?.business_plans;
            return (
              <div key={l.id} className="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
                <div>
                  <p className="text-sm font-bold text-navy-900">{l.name}</p>
                  <p className="text-xs text-navy-600">{[l.city, l.country_code].filter(Boolean).join(", ")}</p>
                </div>
                <div className="flex items-center gap-2">
                  {plan ? (
                    <Badge tone="brand"><Check className="size-3" /> {plan.name}</Badge>
                  ) : (
                    <Badge tone="neutral">No plan</Badge>
                  )}
                  <Badge tone={l.moderation_status === "approved" ? "success" : "accent"}>
                    {l.moderation_status.replaceAll("_"," ")}
                  </Badge>
                </div>
              </div>
            );
          })}
        </div>
      </Card>

      <PlanSelector
        businessId={b.id}
        locations={(locs ?? []).map((l: any) => ({ id: l.id, name: l.name, city: l.city, country: l.country_code }))}
        plans={plans ?? []}
        existingSubs={subs ?? []}
      />

      <div className="rounded-lg bg-soft p-4 text-xs text-navy-600">
        <p className="mb-1 font-bold text-navy-900">How plans work</p>
        <ul className="list-disc space-y-1 pl-4">
          <li><b>Basic â‚¦1,000</b> â€” per location, public listing.</li>
          <li><b>Verified â‚¦7,000/year</b> â€” up to 3 selected locations, verified badge after approval.</li>
          <li><b>Featured â‚¦35,000/year</b> â€” selected verified locations get priority placement.</li>
          <li><b>Growth â‚¦75,000/year</b> â€” advanced analytics + promotional tools.</li>
          <li><b>Scaling â‚¦150,000/year</b> â€” multiple locations, centralized analytics.</li>
          <li>Upgrades preserve your selected locations automatically.</li>
          <li>Payments will be processed in Phase 4. Until then, subscriptions stay in <i>pending_payment</i>.</li>
        </ul>
      </div>
    </div>
  );
}