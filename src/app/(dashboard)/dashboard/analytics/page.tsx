import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export const metadata: Metadata = { title: "Business Analytics" };

export default async function AnalyticsPage() {
  const user = await requireUser("/dashboard/analytics");
  const supabase = await createClient();
  const { data: biz } = await supabase.from("businesses").select("id,name").eq("owner_id", user.id).limit(1).single();

  const { data: stats } = biz
    ? await supabase.from("business_daily_stats").select("*").eq("business_id", biz.id).order("day", { ascending: false }).limit(30)
    : { data: [] };

  const totals = (stats ?? []).reduce(
    (a, r: any) => {
      a[r.event_type] = (a[r.event_type] ?? 0) + r.count;
      return a;
    },
    {} as Record<string, number>
  );

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Analytics</h1>
        <p className="text-sm text-navy-600">
          Privacy-preserving insights â€” no individual visitor data is stored.
        </p>
      </div>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {(["view","call_click","website_click","direction_click"] as const).map((k) => (
          <Card key={k} className="p-4">
            <p className="text-xs font-semibold uppercase text-navy-600">{k.replaceAll("_"," ")}</p>
            <p className="mt-1 text-2xl font-extrabold text-navy-900">{(totals as any)[k] ?? 0}</p>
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
                {(stats ?? []).map((r: any) => (
                  <tr key={`${r.day}-${r.event_type}-${r.country}`} className="border-b border-line last:border-0">
                    <td className="py-2">{r.day}</td>
                    <td className="capitalize">{r.event_type.replaceAll("_"," ")}</td>
                    <td>{r.country ?? "â€”"}</td>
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