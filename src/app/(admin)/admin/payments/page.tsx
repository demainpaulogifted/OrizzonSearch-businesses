import { createClient } from "@/lib/supabase/server";
export default async function AdminPaymentsPage() {
  const db = (await createClient()) as any;
  const { data: transactions, error } = await db.from("transactions")
    .select("id,user_id,business_id,transaction_type,amount,currency,payment_status,gateway_transaction_id,created_at,businesses(name)")
    .order("created_at", { ascending: false }).limit(300);
  const rows = transactions ?? [];
  const totals = new Map<string, number>();
  for (const row of rows.filter((x: any) => x.payment_status === "successful")) {
    totals.set(row.currency, (totals.get(row.currency) ?? 0) + Number(row.amount));
  }
  return <div className="space-y-6"><div><h1 className="text-3xl font-extrabold text-navy-900">Payment management</h1><p className="mt-2 text-sm text-navy-600">Verified Flutterwave collections and preserved transaction records.</p></div>
    {error && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error.message}</p>}
    <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">{Array.from(totals.entries()).map(([currency,total]) => <div key={currency} className="rounded-xl border border-line bg-white p-5"><p className="text-xs text-navy-600">Successful revenue Â· {currency}</p><p className="mt-1 text-2xl font-extrabold text-navy-900">{currency} {total.toLocaleString()}</p></div>)}</div>
    <div className="overflow-x-auto rounded-xl border border-line bg-white"><table className="w-full min-w-[950px]"><thead className="bg-navy-50"><tr>{["Business","Transaction","Amount","Status","Reference","Date"].map(x => <th key={x} className="p-4 text-left text-sm font-semibold text-navy-700">{x}</th>)}</tr></thead>
      <tbody>{rows.map((tx: any) => <tr key={tx.id} className="border-t border-line"><td className="p-4 text-sm">{tx.businesses?.name ?? tx.user_id}</td><td className="p-4 text-sm">{tx.transaction_type}</td><td className="p-4 text-sm font-semibold">{tx.currency} {Number(tx.amount).toLocaleString()}</td><td className="p-4 text-xs font-semibold">{tx.payment_status}</td><td className="p-4 text-xs">{tx.gateway_transaction_id ?? "â€”"}</td><td className="p-4 text-xs">{new Date(tx.created_at).toLocaleString()}</td></tr>)}
      {!rows.length && !error && <tr><td colSpan={6} className="p-10 text-center text-sm text-navy-500">No transactions recorded.</td></tr>}</tbody></table></div>
  </div>;
}