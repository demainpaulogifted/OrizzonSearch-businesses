"use server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getCurrentUser } from "@/lib/auth/guards";
import { getFlutterwaveConfig, initializeFlutterwavePayment } from "@/lib/payments/flutterwave";
import type { ActionState } from "@/lib/validation";

export type PlanPurchaseResult = ActionState & { paymentUrl?: string };
const requestSchema = z.object({ planId: z.string().uuid(), businessId: z.string().uuid(), locationIds: z.array(z.string().uuid()).min(1) });

async function startPlanCheckout(planId: string, businessId: string, locationIds: string[], previousSubscriptionId?: string): Promise<PlanPurchaseResult> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to purchase a plan." };
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address for Flutterwave checkout." };
  const supabase = await createClient();
  const db = supabase as any;
  const { data: plan, error: planError } = await db.from("business_plans").select("*").eq("id", planId).eq("is_active", true).single();
  if (planError || !plan) return { ok: false, message: null, error: "Plan is not available." };

  const ids = [...new Set(locationIds)];
  if (ids.length !== locationIds.length || ids.length < 1 || ids.length > Number(plan.location_capacity)) {
    return { ok: false, message: null, error: `Select between 1 and ${plan.location_capacity} locations for this plan.` };
  }
  const { data: locations, error: locationsError } = await db.from("business_locations")
    .select("id,business_id,country_code,businesses!inner(owner_id)")
    .eq("business_id", businessId).in("id", ids);
  if (locationsError || !locations || locations.length !== ids.length ||
      locations.some((l: any) => l.businesses?.owner_id !== user.id || l.country_code !== plan.country_code)) {
    return { ok: false, message: null, error: "Selected locations must belong to this business, your account and the plan's country." };
  }
  if (previousSubscriptionId) {
    const { data: previous } = await db.from("subscriptions").select("id,owner_id,status")
      .eq("id", previousSubscriptionId).eq("owner_id", user.id).maybeSingle();
    if (!previous || !["active","trial","past_due","expired"].includes(previous.status)) {
      return { ok: false, message: null, error: "The subscription to renew or upgrade was not found." };
    }
  }

  const { data: gateway, error: gatewayError } = await db.from("payment_gateways").select("id")
    .eq("provider", "flutterwave").eq("country_code", plan.country_code).eq("is_enabled", true).maybeSingle();
  if (gatewayError || !gateway) return { ok: false, message: null, error: "Flutterwave is not enabled for this plan's country." };
  const config = await getFlutterwaveConfig(plan.country_code);
  if (!config) return { ok: false, message: null, error: "Flutterwave credentials are not configured for this country." };

  const snapshot = {
    plan_id: plan.id, tier: plan.tier, name: plan.name, description: plan.description,
    price_amount: Number(plan.price_amount), currency_code: plan.currency_code,
    country_code: plan.country_code, duration_days: Number(plan.duration_days),
    location_capacity: Number(plan.location_capacity), location_ids: ids,
    replaced_subscription_id: previousSubscriptionId ?? null, captured_at: new Date().toISOString(),
  };
  const serviceDb = createAdminClient() as any;
  const { data: subscription, error: subscriptionError } = await serviceDb.from("subscriptions").insert({
    owner_id: user.id, plan_id: plan.id, country_code: plan.country_code, currency_code: plan.currency_code,
    amount_paid: 0, amount_snapshot: Number(plan.price_amount), plan_snapshot: snapshot,
    payment_status: "unpaid", status: "pending_payment",
  }).select("id").single();
  if (subscriptionError || !subscription) return { ok: false, message: null, error: subscriptionError?.message || "Could not create pending subscription." };

  const { error: selectionError } = await serviceDb.from("subscription_locations").insert(ids.map(id => ({ subscription_id: subscription.id, business_location_id: id })));
  if (selectionError) {
    await serviceDb.from("subscriptions").update({ status: "cancelled", payment_status: "failed" }).eq("id", subscription.id);
    return { ok: false, message: null, error: selectionError.message };
  }

  const txRef = `ORZ-SUB-${crypto.randomUUID()}`;
  const { data: transaction, error: transactionError } = await serviceDb.from("transactions").insert({
    user_id: user.id, business_id: businessId, transaction_type: previousSubscriptionId ? "upgrade" : "subscription",
    related_id: plan.id, subscription_id: subscription.id, gateway_id: gateway.id,
    gateway_transaction_id: txRef, amount: Number(plan.price_amount), currency: plan.currency_code,
    payment_status: "pending", metadata: { purpose: "business_plan", subscription_id: subscription.id, plan_snapshot: snapshot },
  }).select("id").single();
  if (transactionError || !transaction) {
    await serviceDb.from("subscriptions").update({ status: "cancelled", payment_status: "failed" }).eq("id", subscription.id);
    return { ok: false, message: null, error: transactionError?.message || "Could not create payment transaction." };
  }

  try {
    const checkout = await initializeFlutterwavePayment(config, Number(plan.price_amount), plan.currency_code, user.email, txRef);
    revalidatePath(`/dashboard/businesses/${businessId}/plans`);
    return { ok: true, error: null, message: "Redirecting to secure Flutterwave checkout.", paymentUrl: checkout.link };
  } catch (error: any) {
    const admin = createAdminClient();
    await admin.from("transactions").update({ payment_status: "failed", metadata: { purpose: "business_plan", subscription_id: subscription.id, plan_snapshot: snapshot, checkout_error: String(error?.message || "initialization failed") } }).eq("id", transaction.id).eq("payment_status", "pending");
    await admin.from("subscriptions").update({ status: "cancelled", payment_status: "failed" }).eq("id", subscription.id).eq("status", "pending_payment");
    return { ok: false, message: null, error: error?.message || "Flutterwave checkout could not be initialized." };
  }
}

export async function purchasePlan(_prev: ActionState, formData: FormData): Promise<PlanPurchaseResult> {
  const parsed = requestSchema.safeParse({ planId: formData.get("planId"), businessId: formData.get("businessId"), locationIds: formData.getAll("locationIds") });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0]?.message || "Invalid plan selection." };
  return startPlanCheckout(parsed.data.planId, parsed.data.businessId, parsed.data.locationIds);
}

export async function upgradePlan(_prev: ActionState, formData: FormData): Promise<PlanPurchaseResult> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to upgrade." };

  const previousId = String(formData.get("previousSubscriptionId") || "");
  const newPlanId = String(formData.get("newPlanId") || "");
  const selectedIds = formData.getAll("locationIds").map(String);

  if (!z.string().uuid().safeParse(previousId).success ||
      !z.string().uuid().safeParse(newPlanId).success ||
      selectedIds.length === 0 ||
      selectedIds.some(id => !z.string().uuid().safeParse(id).success)) {
    return { ok: false, message: null, error: "Invalid upgrade request or location selection." };
  }

  const db = (await createClient()) as any;
  const { data: previous } = await db.from("subscriptions")
    .select("id,owner_id,status,subscription_locations(business_location_id,business_locations(business_id))")
    .eq("id", previousId).eq("owner_id", user.id).maybeSingle();

  if (!previous || !["active", "trial", "past_due"].includes(previous.status)) {
    return { ok: false, message: null, error: "An active subscription to upgrade was not found." };
  }

  const oldLocations = previous.subscription_locations ?? [];
  const businessId = oldLocations[0]?.business_locations?.business_id;
  if (!businessId || oldLocations.some((x: any) => x.business_locations?.business_id !== businessId)) {
    return { ok: false, message: null, error: "The previous plan does not have one business location group." };
  }

  const selected = new Set(selectedIds);
  if (oldLocations.some((x: any) => !selected.has(x.business_location_id))) {
    return { ok: false, message: null, error: "An upgrade must carry forward every location covered by the existing subscription." };
  }

  return startPlanCheckout(newPlanId, businessId, selectedIds, previousId);
}

export async function renewSubscription(subscriptionId: string): Promise<PlanPurchaseResult> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to renew." };
  if (!z.string().uuid().safeParse(subscriptionId).success) return { ok: false, message: null, error: "Invalid subscription." };
  const db = (await createClient()) as any;
  const { data: previous } = await db.from("subscriptions").select("id,owner_id,plan_id,subscription_locations(business_location_id,business_locations(business_id))")
    .eq("id", subscriptionId).eq("owner_id", user.id).maybeSingle();
  if (!previous) return { ok: false, message: null, error: "Subscription not found." };
  const locations = previous.subscription_locations ?? [];
  const businessId = locations[0]?.business_locations?.business_id;
  if (!businessId || locations.some((x: any) => x.business_locations?.business_id !== businessId)) return { ok: false, message: null, error: "Could not resolve the subscription's business locations." };
  return startPlanCheckout(previous.plan_id, businessId, locations.map((x: any) => x.business_location_id), subscriptionId);
}
