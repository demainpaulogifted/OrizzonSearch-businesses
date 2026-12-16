import type { Metadata } from "next";
import Link from "next/link";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export const metadata: Metadata = { title: "Business Analytics" };

export default async function AnalyticsPage() {
  const user = await requireUser("/dashboard/analytics");
  const supabase = await createClient();
  const db = supabase as any;

  const { data: biz } = await db.from("businesses")
    .select("id,name")
    .eq("owner_id", user.id)
    .limit(1)
    .maybeSingle();

  const { data: locations } = biz
    ? await db.from("business_locations").select("id,name").eq("business_id", biz.id)
    : { data: [] };

  const locationIds = (locations ?? []).map((x: any) => x.id);
  let entitled = false;

  for (const locationId of locationIds) {
    const { data } = await db.rpc("location_has_entitlement", {
      loc_id: locationId,
      entitlement_key: "advanced_analytics",
    });
    if (data === true) {
      entitled = true;
      break;
    }
  }

  if (!entitled) {
    return (
      <div className="mx-auto max-w-3xl space-y-4">
        <Card className="p-6 md:p-8">
          <p className="text-xs font-bold uppercase tracking-wide text-primary-700">Growth plan feature</p>
          <h1 className="mt-2 text-2xl font-extrabold text-navy-900">Advanced Analytics</h1>
          <p className="mt-3 text-sm leading-6 text-navy-600">
            Detailed business analytics are available to locations covered by an active plan
            with the advanced_analytics entitlement.
          </p>
          <p className="mt-2 text-sm text-navy-600">
            Your current subscription does not grant this feature.
          </p>
          <Link href={biz ? `/dashboard/businesses/${biz.id}/plans` : "/dashboard/businesses"}
            className="mt-5 inline-flex rounded-lg bg-brand-600 px-4 py-2.5 text-sm font-semibold text-white">
            View business plans
          </Link>
        </Card>
      </div>
    );
  }

  const { data: stats } = biz
    ? await db.from("business_daily_stats").select("*")
        .eq("business_id", biz.id).order("day", { ascending: false }).limit(30)
    : { data: [] };

  const totals = (stats ?? []).reduce((a: Record<string, number>, r: any) => {
    a[r.event_type] = (a[r.event_type] ?? 0) + Number(r.count || 0);
    return a;
  }, {});

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Analytics</h1>
        <p className="text-sm text-navy-600">Privacy-preserving insights — no individual visitor data is stored.</p>
      </div>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {(["view","call_click","website_click","direction_click"] as const).map(k => (
          <Card key={k} className="p-4">
            <p className="text-xs font-semibold uppercase text-navy-600">{k.replaceAll("_"," ")}</p>
            <p className="mt-1 text-2xl font-extrabold text-navy-900">{totals[k] ?? 0}</p>
            <p className="text-[11px] text-navy-600">Last 30 days</p>
          </Card>
        ))}
      </div>
      <Card className="p-5">
        <p className="mb-3 text-sm font-bold text-navy-900">Daily breakdown</p>
        {(!stats || stats.length === 0) ? (
          <p className="text-sm text-navy-600">No analytics yet. Views are recorded as visitors land on your profile.</p>
        ) : (
          <div className="max-h-80 overflow-y-auto">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-white">
                <tr className="border-b border-line text-xs text-navy-600">
                  <th className="py-2 text-left">Day</th>
                  <th className="text-left">Event</th>
                  <th className="text-left">Country</th>
                  <th className="text-right">Count</th>
                </tr>
              </thead>
              <tbody>
                {stats.map((r: any) => (
                  <tr key={`${r.day}-${r.event_type}-${r.country}`} className="border-b border-line last:border-0">
                    <td className="py-2">{r.day}</td>
                    <td className="capitalize">{r.event_type.replaceAll("_"," ")}</td>
                    <td>{r.country ?? "—"}</td>
                    <td className="text-right font-semibold">{r.count}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
}
