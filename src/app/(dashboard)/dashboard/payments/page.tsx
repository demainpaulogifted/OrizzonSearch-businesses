import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";
export const metadata: Metadata = { title: "Payment history" };
export default async function PaymentsPage() {
  const user = await requireUser("/dashboard/payments");
  const db = (await createClient()) as any;
  const { data: transactions, error } = await db.from("transactions")
    .select("id,transaction_type,amount,currency,payment_status,gateway_transaction_id,created_at")
    .eq("user_id", user.id).order("created_at", { ascending: false }).limit(200);
  return <div className="space-y-5"><div><h1 className="text-2xl font-extrabold text-navy-900">Payment history</h1><p className="mt-1 text-sm text-navy-600">Your listing, subscription and promotion transactions.</p></div>
    {error && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error.message}</p>}
    <div className="space-y-2">{(transactions ?? []).map((tx: any) => <Card key={tx.id} className="flex flex-wrap items-center justify-between gap-3 p-4"><div><p className="text-sm font-bold text-navy-900">{tx.transaction_type.replaceAll("_", " ")}</p><p className="text-xs text-navy-600">{new Date(tx.created_at).toLocaleString()} Â· {tx.gateway_transaction_id ?? "No reference"}</p></div><div className="text-right"><p className="text-sm font-extrabold text-navy-900">{tx.currency} {Number(tx.amount).toLocaleString()}</p><p className="text-xs text-navy-600">{tx.payment_status}</p></div></Card>)}
      {!transactions?.length && !error && <Card className="p-8 text-center text-sm text-navy-600">No payment records yet.</Card>}</div>
  </div>;
}