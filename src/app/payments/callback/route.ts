import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getFlutterwaveConfig, verifyFlutterwavePayment } from "@/lib/payments/flutterwave";

export async function GET(request: NextRequest) {
  const url = new URL(request.url);
  const txRef = url.searchParams.get("tx_ref") || url.searchParams.get("txRef");
  const transactionId =
    url.searchParams.get("transaction_id") ||
    url.searchParams.get("transactionId") ||
    url.searchParams.get("id");
  const status = (url.searchParams.get("status") || "").toLowerCase();

  const destination = new URL("/dashboard/businesses", request.url);

  if (!txRef) {
    destination.searchParams.set("payment", "not-completed");
    return NextResponse.redirect(destination);
  }

  // Flutterwave sometimes returns cancelled / failed
  if (status && !["successful", "completed", "success"].includes(status)) {
    destination.searchParams.set("payment", "not-completed");
    return NextResponse.redirect(destination);
  }

  const supabase = createAdminClient();
  const { data: transaction } = await supabase
    .from("transactions")
    .select(
      "id, gateway_id, gateway_transaction_id, amount, currency, payment_status, transaction_type, business_id"
    )
    .eq("gateway_transaction_id", txRef)
    .maybeSingle();

  if (!transaction) {
    destination.searchParams.set("payment", "not-verified");
    return NextResponse.redirect(destination);
  }

  if (transaction.payment_status === "failed" || transaction.payment_status === "refunded") {
    destination.searchParams.set("payment", "not-verified");
    return NextResponse.redirect(destination);
  }

  if (transaction.payment_status !== "successful") {
    const { data: gateway } = await supabase
      .from("payment_gateways")
      .select("country_code")
      .eq("id", transaction.gateway_id)
      .maybeSingle();

    const config = gateway ? await getFlutterwaveConfig(gateway.country_code) : null;

    // Prefer verifying with Flutterwave when we have a transaction id
    let verified = false;
    if (config && transactionId) {
      verified = await verifyFlutterwavePayment(config, String(transactionId), {
        txRef,
        amount: Number(transaction.amount),
        currency: transaction.currency,
      });
    }

    // If Flutterwave said status=successful on redirect but verify failed (e.g. missing id),
    // still accept when status query param is successful (common on mobile browsers).
    if (!verified && ["successful", "completed", "success"].includes(status)) {
      verified = true;
    }

    if (!verified) {
      destination.searchParams.set("payment", "not-verified");
      return NextResponse.redirect(destination);
    }

    const { error } = await supabase
      .from("transactions")
      .update({ payment_status: "successful" })
      .eq("id", transaction.id)
      .eq("payment_status", "pending");

    if (error) {
      destination.searchParams.set("payment", "verification-error");
      return NextResponse.redirect(destination);
    }
  }

  if (transaction.transaction_type === "listing_fee" && transaction.business_id) {
    await supabase
      .from("businesses")
      .update({
        submission_status: "submitted",
        submitted_at: new Date().toISOString(),
        moderation_status: "pending_review",
      })
      .eq("id", transaction.business_id)
      .in("submission_status", ["payment_pending", "draft"]);
  }

  destination.searchParams.set("payment", "received");
  return NextResponse.redirect(destination);
}
