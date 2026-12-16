import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, Check } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, Card } from "@/components/ui";
import { PlanSelector } from "./plan-selector";

export const metadata: Metadata = { title: "Business plans" };
export default async function PlansPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ payment?: string }> }) {
  const { id } = await params;
  const { payment } = await searchParams;
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const db = supabase as any;
  const { data: business } = await db.from("businesses").select("id,name").eq("id", id).eq("owner_id", user.id).single();
  if (!business) notFound();
  const { data: locations } = await db.from("business_locations").select("id,name,city,country_code,moderation_status")
    .eq("business_id", id).order("created_at");
  const countryCode = locations?.find((x: any) => x.country_code)?.country_code ?? null;
  const { data: plans } = countryCode
    ? await db.from("business_plans").select("id,tier,name,description,price_amount,currency_code,country_code,duration_days,location_capacity,is_active")
        .eq("country_code", countryCode).eq("is_active", true).order("price_amount")
    : { data: [] };
  const { data: subscriptions } = await db.from("subscriptions")
    .select("id,plan_id,status,payment_status,expires_at,amount_snapshot,currency_code,plan_snapshot,created_at,subscription_locations(business_location_id,business_locations(business_id))")
    .eq("owner_id", user.id).order("created_at", { ascending: false }).limit(100);
  const businessSubscriptions = (subscriptions ?? []).filter((sub: any) => (sub.subscription_locations ?? []).some((sl: any) => sl.business_locations?.business_id === business.id));
  return (
    <div className="space-y-4">
      <Link href="/dashboard/businesses" className="inline-flex items-center gap-1 text-sm text-primary-700"><ArrowLeft className="size-4" /> All businesses</Link>
      {payment === "subscription-received" && <div role="status" className="rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800">Flutterwave payment verified. Your plan is now active.</div>}
      <div><h1 className="text-xl font-extrabold text-navy-900">{business.name} â€” Plans</h1>
        <p className="text-sm text-navy-600">Plan prices and limits are set by OrizzonSearch administrators. Checkout is processed and verified by Flutterwave.</p></div>
      <Card className="p-5">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Your business locations</h2>
        <div className="space-y-2">{(locations ?? []).map((location: any) => <div key={location.id} className="flex items-center justify-between rounded-lg border border-line p-3">
          <div><p className="text-sm font-bold text-navy-900">{location.name}</p><p className="text-xs text-navy-600">{[location.city, location.country_code].filter(Boolean).join(", ")}</p></div>
          <Badge tone={location.moderation_status === "approved" ? "success" : "accent"}>{location.moderation_status.replaceAll("_"," ")}</Badge>
        </div>)}</div>
      </Card>
      {!countryCode ? <Card className="p-5 text-sm text-navy-600">Add a country to at least one business location before purchasing a country-priced plan.</Card> : <PlanSelector businessId={business.id}
        countryCode={countryCode}
        locations={(locations ?? []).filter((x: any) => x.country_code === countryCode).map((x: any) => ({ id: x.id, name: x.name, city: x.city, country: x.country_code }))}
        plans={plans ?? []} existingSubs={businessSubscriptions} />}
      <Card className="p-4"><h2 className="mb-2 text-sm font-extrabold text-navy-900">Subscription history</h2>
        <div className="space-y-2">{businessSubscriptions.map((sub: any) => <div key={sub.id} className="flex flex-wrap items-center justify-between gap-2 border-b border-line py-2 last:border-0">
          <div><p className="text-sm font-semibold text-navy-900">{sub.plan_snapshot?.name ?? "Business plan"}</p><p className="text-xs text-navy-600">{sub.currency_code} {Number(sub.amount_snapshot).toLocaleString()} Â· {sub.expires_at ? `Expires ${new Date(sub.expires_at).toLocaleDateString()}` : "No fixed expiry"}</p></div>
          <Badge tone={sub.status === "active" ? "success" : sub.status === "pending_payment" ? "accent" : "neutral"}>{sub.status.replaceAll("_"," ")}</Badge>
        </div>)}{businessSubscriptions.length === 0 && <p className="text-sm text-navy-600">No subscriptions yet.</p>}</div>
      </Card>
    </div>
  );
}