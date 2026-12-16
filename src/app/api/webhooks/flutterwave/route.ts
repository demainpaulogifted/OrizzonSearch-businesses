import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getFlutterwaveConfig, verifyFlutterwaveWebhook, verifyFlutterwavePayment } from "@/lib/payments/flutterwave";

export async function POST(request: NextRequest) {
  const payload = await request.text();
  let body: any;
  try { body = JSON.parse(payload); } catch { return NextResponse.json({ error: "Invalid JSON" }, { status: 400 }); }
  const txRef = body?.data?.tx_ref;
  const transactionId = body?.data?.id;
  const signature = request.headers.get("verif-hash");
  if (!signature || !txRef || !transactionId) return NextResponse.json({ error: "Invalid webhook data" }, { status: 400 });

  const admin = createAdminClient();
  const { data: transaction, error } = await admin.from("transactions")
    .select("id,gateway_id,gateway_transaction_id,amount,currency,payment_status,transaction_type,business_id,subscription_id")
    .eq("gateway_transaction_id", txRef).maybeSingle();
  if (error || !transaction) return NextResponse.json({ error: "Transaction not found" }, { status: 404 });
  if (transaction.payment_status === "successful") {
    if (transaction.transaction_type === "listing_fee" && transaction.business_id) {
      await admin.from("businesses").update({ submission_status: "submitted", submitted_at: new Date().toISOString() })
        .eq("id", transaction.business_id).eq("submission_status", "payment_pending");
    }
    return NextResponse.json({ received: true, already_processed: true });
  }
  if (transaction.payment_status !== "pending") return NextResponse.json({ error: "Transaction is not pending" }, { status: 409 });

  const { data: gateway } = await admin.from("payment_gateways").select("country_code").eq("id", transaction.gateway_id).maybeSingle();
  const config = gateway ? await getFlutterwaveConfig(gateway.country_code) : null;
  if (!config || !verifyFlutterwaveWebhook(config, payload, signature)) return NextResponse.json({ error: "Invalid signature" }, { status: 400 });
  if (body.event !== "charge.completed" || body.data.status !== "successful") return NextResponse.json({ received: true });
  const verified = await verifyFlutterwavePayment(config, String(transactionId), { txRef, amount: Number(transaction.amount), currency: transaction.currency });
  if (!verified) return NextResponse.json({ error: "Payment verification failed" }, { status: 400 });

  if (transaction.subscription_id) {
    const { error: finalizeError } = await admin.rpc("finalize_subscription_payment", {
      p_transaction_id: transaction.id, p_flutterwave_transaction_id: String(transactionId),
      p_tx_ref: txRef, p_amount: Number(transaction.amount), p_currency: transaction.currency,
    });
    if (finalizeError) return NextResponse.json({ error: finalizeError.message }, { status: 500 });
  } else {
    const { error: updateError } = await admin.from("transactions").update({ payment_status: "successful" })
      .eq("id", transaction.id).eq("payment_status", "pending");
    if (updateError) return NextResponse.json({ error: "Could not update transaction" }, { status: 500 });
    if (transaction.transaction_type === "listing_fee" && transaction.business_id) {
      const { error: businessError } = await admin.from("businesses").update({ submission_status: "submitted", submitted_at: new Date().toISOString() })
        .eq("id", transaction.business_id).eq("submission_status", "payment_pending");
      if (businessError) return NextResponse.json({ error: "Payment recorded but listing submission update failed" }, { status: 500 });
    }
  }
  return NextResponse.json({ received: true });
}