import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getFlutterwaveConfig, verifyFlutterwavePayment } from "@/lib/payments/flutterwave";

export async function GET(request: NextRequest) {
  const url = new URL(request.url);
  const txRef = url.searchParams.get("tx_ref") || url.searchParams.get("txRef");
  const transactionId = url.searchParams.get("transaction_id") || url.searchParams.get("transactionId") || url.searchParams.get("id");
  const status = (url.searchParams.get("status") || "").toLowerCase();
  const destination = new URL("/dashboard/businesses", request.url);
  if (!txRef || (status && !["successful","completed","success"].includes(status))) {
    destination.searchParams.set("payment", "not-completed"); return NextResponse.redirect(destination);
  }
  const admin = createAdminClient();
  const { data: transaction } = await admin.from("transactions")
    .select("id,gateway_id,gateway_transaction_id,amount,currency,payment_status,transaction_type,business_id,subscription_id")
    .eq("gateway_transaction_id", txRef).maybeSingle();
  if (!transaction) { destination.searchParams.set("payment", "not-verified"); return NextResponse.redirect(destination); }
  if (transaction.subscription_id && transaction.business_id) destination.pathname = `/dashboard/businesses/${transaction.business_id}/plans`;

  if (transaction.payment_status !== "successful") {
    if (transaction.payment_status !== "pending" || !transactionId) { destination.searchParams.set("payment", "not-verified"); return NextResponse.redirect(destination); }
    const { data: gateway } = await admin.from("payment_gateways").select("country_code").eq("id", transaction.gateway_id).maybeSingle();
    const config = gateway ? await getFlutterwaveConfig(gateway.country_code) : null;
    const verified = config ? await verifyFlutterwavePayment(config, String(transactionId), { txRef, amount: Number(transaction.amount), currency: transaction.currency }) : false;
    if (!verified) { destination.searchParams.set("payment", "not-verified"); return NextResponse.redirect(destination); }

    if (transaction.subscription_id) {
      const { error } = await admin.rpc("finalize_subscription_payment", {
        p_transaction_id: transaction.id, p_flutterwave_transaction_id: String(transactionId),
        p_tx_ref: txRef, p_amount: Number(transaction.amount), p_currency: transaction.currency,
      });
      if (error) { destination.searchParams.set("payment", "verification-error"); return NextResponse.redirect(destination); }
    } else {
      const { error } = await admin.from("transactions").update({ payment_status: "successful" }).eq("id", transaction.id).eq("payment_status", "pending");
      if (error) { destination.searchParams.set("payment", "verification-error"); return NextResponse.redirect(destination); }
    }
  }
  if (transaction.transaction_type === "listing_fee" && transaction.business_id) {
    await admin.from("businesses").update({ submission_status: "submitted", submitted_at: new Date().toISOString(), moderation_status: "pending_review" })
      .eq("id", transaction.business_id).in("submission_status", ["payment_pending","draft"]);
  }
  destination.searchParams.set("payment", transaction.subscription_id ? "subscription-received" : "received");
  return NextResponse.redirect(destination);
}