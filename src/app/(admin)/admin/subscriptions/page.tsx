import { createClient } from "@/lib/supabase/server";
export default async function AdminSubscriptionsPage() {
  const db = (await createClient()) as any;
  const { data: subscriptions, error } = await db.from("subscriptions")
    .select("id,owner_id,plan_id,status,payment_status,amount_snapshot,amount_paid,currency_code,starts_at,expires_at,created_at,business_plans(name,tier),profiles(full_name,email)")
    .order("created_at", { ascending: false }).limit(200);
  return <div className="space-y-6"><div><h1 className="text-3xl font-extrabold text-navy-900">Subscription management</h1><p className="mt-2 text-sm text-navy-600">Existing subscriptions and payment states. Records are retained for audit history.</p></div>
    {error && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error.message}</p>}
    <div className="overflow-x-auto rounded-xl border border-line bg-white"><table className="w-full min-w-[900px]"><thead className="bg-navy-50"><tr>{["Owner","Plan","Amount","Payment","Subscription","Start","Expires"].map(x => <th key={x} className="p-4 text-left text-sm font-semibold text-navy-700">{x}</th>)}</tr></thead>
      <tbody>{(subscriptions ?? []).map((sub: any) => <tr key={sub.id} className="border-t border-line"><td className="p-4"><p className="text-sm font-semibold">{sub.profiles?.full_name ?? "â€”"}</p><p className="text-xs text-navy-600">{sub.profiles?.email ?? sub.owner_id}</p></td>
        <td className="p-4 text-sm">{sub.business_plans?.name ?? sub.business_plans?.tier ?? "â€”"}</td><td className="p-4 text-sm">{sub.currency_code} {Number(sub.amount_snapshot).toLocaleString()}</td>
        <td className="p-4 text-xs">{sub.payment_status}</td><td className="p-4 text-xs">{sub.status}</td><td className="p-4 text-xs">{sub.starts_at ? new Date(sub.starts_at).toLocaleDateString() : "â€”"}</td><td className="p-4 text-xs">{sub.expires_at ? new Date(sub.expires_at).toLocaleDateString() : "No fixed expiry"}</td></tr>)}
      {!subscriptions?.length && !error && <tr><td colSpan={7} className="p-10 text-center text-sm text-navy-500">No subscriptions found.</td></tr>}</tbody></table></div>
  </div>;
}