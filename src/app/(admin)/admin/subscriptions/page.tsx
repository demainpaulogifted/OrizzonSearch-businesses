import { createClient } from "@/lib/supabase/server";
import { requireAdmin } from "@/lib/admin/actions";
import { suspendSubscription, reactivateSubscription, cancelSubscription } from "@/lib/subscriptions/admin-actions";

export const metadata = { title: "Subscription Operations" };

export default async function AdminSubscriptionsPage() {
  await requireAdmin(["super_admin", "finance_admin"]);

  const db = (await createClient()) as any;

  const { data: subscriptions, error } = await db
    .from("subscriptions")
    .select("id,owner_id,plan_id,status,payment_status,amount_snapshot,amount_paid,currency_code,starts_at,expires_at,created_at,business_plans(name,tier),profiles(full_name,email)")
    .order("created_at", { ascending: false })
    .limit(500);

  if (error) {
    return <div className="rounded-xl border border-red-200 bg-red-50 p-5 text-red-700">
      Could not load subscription operations: {error.message}
    </div>;
  }

  const rows = subscriptions ?? [];
  const count = (status: string) => rows.filter((s: any) => s.status === status).length;
  const paidRevenue = rows.reduce(
    (sum: number, s: any) => sum + (s.payment_status === "paid" ? Number(s.amount_paid || 0) : 0),
    0
  );

  const metrics = [
    { label: "Subscriptions", value: rows.length },
    { label: "Active", value: count("active") },
    { label: "Pending payment", value: count("pending_payment") },
    { label: "Past due", value: count("past_due") },
    { label: "Expired", value: count("expired") },
    { label: "Suspended", value: count("suspended") },
  ];

  return (
    <div className="space-y-7">
      <header>
        <h1 className="text-3xl font-extrabold text-navy-900">Subscription Operations</h1>
        <p className="mt-2 text-sm text-navy-600">
          Monitor plan activity, payment states, expiry and recorded subscription revenue.
          Historical payment snapshots remain unchanged.
        </p>
      </header>

      <section className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-6">
        {metrics.map((item) => (
          <div key={item.label} className="rounded-xl border border-line bg-white p-4">
            <p className="text-xs font-semibold text-navy-600">{item.label}</p>
            <p className="mt-2 text-2xl font-extrabold text-navy-900">{item.value}</p>
          </div>
        ))}
      </section>

      <section className="rounded-xl border border-line bg-white p-5">
        <p className="text-sm font-semibold text-navy-600">Recorded paid subscription amount</p>
        <p className="mt-1 text-3xl font-extrabold text-navy-900">
          {paidRevenue.toLocaleString(undefined, { maximumFractionDigits: 2 })}
        </p>
        <p className="mt-1 text-xs text-navy-500">
          Sum of amount_paid for paid subscriptions in the latest 500 records. This is not a lifetime revenue figure.
        </p>
      </section>

      <section className="overflow-x-auto rounded-xl border border-line bg-white">
        <div className="border-b border-line p-5">
          <h2 className="font-bold text-navy-900">Recent subscriptions</h2>
          <p className="mt-1 text-xs text-navy-500">Latest 500 records, newest first.</p>
        </div>
        <table className="w-full min-w-[1000px]">
          <thead className="bg-navy-50">
            <tr>
              {["Owner", "Plan", "Snapshot amount", "Paid", "Payment", "Subscription", "Created", "Expires", "Actions"].map((heading) => (
                <th key={heading} className="p-4 text-left text-xs font-bold text-navy-700">{heading}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((sub: any) => (
              <tr key={sub.id} className="border-t border-line">
                <td className="p-4">
                  <p className="text-sm font-semibold">{sub.profiles?.full_name || "Unknown owner"}</p>
                  <p className="text-xs text-navy-500">{sub.profiles?.email || sub.owner_id}</p>
                </td>
                <td className="p-4 text-sm">{sub.business_plans?.name || sub.business_plans?.tier || "Plan snapshot"}</td>
                <td className="p-4 text-sm tabular-nums">{sub.currency_code} {Number(sub.amount_snapshot || 0).toLocaleString()}</td>
                <td className="p-4 text-sm tabular-nums">{sub.currency_code} {Number(sub.amount_paid || 0).toLocaleString()}</td>
                <td className="p-4 text-xs">{sub.payment_status}</td>
                <td className="p-4 text-xs font-semibold">{sub.status}</td>
                <td className="p-4 text-xs">{sub.created_at ? new Date(sub.created_at).toLocaleDateString() : "â€”"}</td>
                <td className="p-4 text-xs">{sub.expires_at ? new Date(sub.expires_at).toLocaleDateString() : "No fixed expiry"}</td>
                <td className="p-3">
                  <div className="flex min-w-[230px] flex-col gap-2">
                    <form action={suspendSubscription} className="flex gap-1">
                      <input type="hidden" name="subscription_id" value={sub.id} />
                      <input name="reason" required minLength={5} placeholder="Reason for suspension" className="min-w-0 flex-1 rounded border px-2 py-1 text-xs" />
                      <button className="rounded bg-amber-600 px-2 py-1 text-xs font-semibold text-white">Suspend</button>
                    </form>
                    <form action={reactivateSubscription} className="flex gap-1">
                      <input type="hidden" name="subscription_id" value={sub.id} />
                      <input name="reason" required minLength={5} placeholder="Reason for reactivation" className="min-w-0 flex-1 rounded border px-2 py-1 text-xs" />
                      <button className="rounded bg-green-700 px-2 py-1 text-xs font-semibold text-white">Reactivate</button>
                    </form>
                    <form action={cancelSubscription} className="flex gap-1">
                      <input type="hidden" name="subscription_id" value={sub.id} />
                      <input name="reason" required minLength={5} placeholder="Reason for cancellation" className="min-w-0 flex-1 rounded border px-2 py-1 text-xs" />
                      <button className="rounded bg-red-700 px-2 py-1 text-xs font-semibold text-white">Cancel</button>
                    </form>
                  </div>
                </td>
              </tr>
            ))}
            {rows.length === 0 && (
              <tr><td colSpan={8} className="p-10 text-center text-sm text-navy-500">No subscriptions found.</td></tr>
            )}
          </tbody>
        </table>
      </section>
    </div>
  );
}
