"use server";

import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { requirePermission } from "@/lib/auth/guards";
import { logAudit } from "@/lib/admin/actions";

async function transitionSubscription(formData: FormData, action: string): Promise<void> {
  await requirePermission("finance.manage");

  const subscriptionId = String(formData.get("subscription_id") || "").trim();
  const reason = String(formData.get("reason") || "").trim();

  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(subscriptionId)) {
    throw new Error("Invalid subscription ID.");
  }

  if (reason.length < 5 || reason.length > 1000) {
    throw new Error("Enter a reason between 5 and 1000 characters.");
  }

  const db = await createClient();
  const { data, error } = await db.rpc("admin_transition_subscription", {
    p_subscription_id: subscriptionId,
    p_action: action,
    p_reason: reason,
  });

  if (error) throw new Error(error.message);

  await logAudit("subscription_" + action, "subscription", subscriptionId, {
    reason,
    result: data,
  });

  revalidatePath("/admin/subscriptions");
  revalidatePath("/dashboard/businesses");
}

export async function suspendSubscription(formData: FormData): Promise<void> {
  await transitionSubscription(formData, "suspend");
}

export async function reactivateSubscription(formData: FormData): Promise<void> {
  await transitionSubscription(formData, "reactivate");
}

export async function cancelSubscription(formData: FormData): Promise<void> {
  await transitionSubscription(formData, "cancel");
}
