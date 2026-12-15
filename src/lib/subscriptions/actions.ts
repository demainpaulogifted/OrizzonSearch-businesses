"use server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import type { ActionState } from "@/lib/validation";

const purchaseSchema = z.object({
  planId: z.string().uuid(),
  locationIds: z.array(z.string().uuid()).min(1),
});

// Create a subscription in pending_payment state. Phase 4 will activate on verified payment.
export async function purchasePlan(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to purchase a plan." };
  const planId = formData.get("planId");
  const rawLocs = formData.getAll("locationIds");
  const parsed = purchaseSchema.safeParse({ planId, locationIds: rawLocs });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const { data: plan, error: planErr } = await supabase
    .from("business_plans").select("*").eq("id", parsed.data.planId).eq("is_active", true).single();
  if (planErr || !plan) return { ok: false, message: null, error: "Plan not found or unavailable." };

  if (parsed.data.locationIds.length > plan.location_capacity) {
    return { ok: false, message: null, error: `This plan covers up to ${plan.location_capacity} locations. You selected ${parsed.data.locationIds.length}.` };
  }

  // Verify all locations are owned by the current user.
  const { data: owned } = await supabase.from("business_locations").select("id").in("id", parsed.data.locationIds);
  const ownedIds = new Set((owned ?? []).map((r) => r.id));
  if (ownedIds.size !== parsed.data.locationIds.length) {
    return { ok: false, message: null, error: "One or more locations are not yours." };
  }

  const startsAt = new Date();
  const expiresAt = plan.duration_days > 0
    ? new Date(startsAt.getTime() + plan.duration_days * 86400000)
    : null;

  const { data: sub, error: subErr } = await supabase
    .from("subscriptions").insert({
      owner_id: user.id, plan_id: plan.id,
      country_code: plan.country_code, currency_code: plan.currency_code,
      amount_paid: 0, amount_snapshot: plan.price_amount,
      payment_status: "unpaid", status: "pending_payment",
      starts_at: startsAt.toISOString(),
      renews_at: expiresAt?.toISOString() ?? null,
      expires_at: expiresAt?.toISOString() ?? null,
    }).select("id").single();
  if (subErr || !sub) return { ok: false, message: null, error: subErr?.message || "Failed to create subscription." };

  const { error: locErr } = await supabase.from("subscription_locations").insert(
    parsed.data.locationIds.map((lid) => ({ subscription_id: sub.id, business_location_id: lid }))
  );
  if (locErr) return { ok: false, message: null, error: locErr.message };

  revalidatePath("/dashboard/businesses");
  return {
    ok: true, error: null,
    message: `${plan.name} selected for ${parsed.data.locationIds.length} location(s). Proceed to payment in Phase 4.`,
  };
}

// Upgrade: carry locations forward from previous sub.
export async function upgradePlan(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to upgrade." };
  const previousSubId = formData.get("previousSubId");
  const newPlanId = formData.get("newPlanId");
  if (typeof previousSubId !== "string" || typeof newPlanId !== "string") {
    return { ok: false, message: null, error: "Invalid upgrade request." };
  }

  const supabase = await createClient();
  const { data: prev } = await supabase.from("subscriptions").select("*").eq("id", previousSubId).single();
  if (!prev || prev.owner_id !== user.id) return { ok: false, message: null, error: "Previous subscription not found." };

  const { data: newPlan } = await supabase.from("business_plans").select("*").eq("id", newPlanId).eq("is_active", true).single();
  if (!newPlan) return { ok: false, message: null, error: "New plan not available." };

  const { data: prevLocs } = await supabase.from("subscription_locations").select("business_location_id").eq("subscription_id", prev.id);
  const carryIds = (prevLocs ?? []).map((l) => l.business_location_id);
  if (carryIds.length > newPlan.location_capacity) {
    return { ok: false, message: null, error: `The ${newPlan.name} plan supports ${newPlan.location_capacity} locations; your previous subscription covered ${carryIds.length}.` };
  }

  // Mark old sub expired (preserve history)
  await supabase.from("subscription_history").insert({
    subscription_id: prev.id, previous_status: prev.status, new_status: "expired", reason: "Upgraded to new plan",
  });
  await supabase.from("subscriptions").update({ status: "expired" }).eq("id", prev.id);

  const startsAt = new Date();
  const expiresAt = newPlan.duration_days > 0
    ? new Date(startsAt.getTime() + newPlan.duration_days * 86400000) : null;

  const { data: newSub } = await supabase.from("subscriptions").insert({
    owner_id: user.id, plan_id: newPlan.id,
    country_code: newPlan.country_code, currency_code: newPlan.currency_code,
    amount_paid: 0, amount_snapshot: newPlan.price_amount,
    payment_status: "unpaid", status: "pending_payment",
    starts_at: startsAt.toISOString(),
    renews_at: expiresAt?.toISOString() ?? null,
    expires_at: expiresAt?.toISOString() ?? null,
  }).select("id").single();
  if (!newSub) return { ok: false, message: null, error: "Upgrade failed to create." };

  await supabase.from("subscription_locations").insert(
    carryIds.map((lid) => ({ subscription_id: newSub.id, business_location_id: lid, carried_from_id: prev.id }))
  );

  revalidatePath("/dashboard/businesses");
  return { ok: true, error: null, message: `Upgraded to ${newPlan.name}. ${carryIds.length} location(s) carried forward.` };
}