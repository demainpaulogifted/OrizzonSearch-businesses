"use server";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { requireAdmin, logAudit } from "@/lib/admin/actions";

export async function saveBusinessPlanPrice(formData: FormData) {
  const adminId = await requireAdmin(["super_admin", "finance_admin"]);
  const planId = String(formData.get("plan_id") || "").trim();
  const tier = String(formData.get("tier") || "").trim().toLowerCase();
  const countryCode = String(formData.get("country_code") || "").trim().toUpperCase();
  const currencyCode = String(formData.get("currency_code") || "").trim().toUpperCase();
  const name = String(formData.get("name") || "").trim();
  const description = String(formData.get("description") || "").trim();
  const amount = Number(formData.get("price_amount"));
  const durationDays = Number(formData.get("duration_days"));
  const capacity = Number(formData.get("location_capacity"));
  const isActive = formData.get("is_active") === "on";

  if (!["basic","verified","featured","growth","scaling"].includes(tier) ||
      !/^[A-Z]{2}$/.test(countryCode) || !/^[A-Z]{3}$/.test(currencyCode) ||
      !name || name.length > 100 || !Number.isFinite(amount) || amount <= 0 ||
      !Number.isInteger(durationDays) || durationDays < 0 || durationDays > 3650 ||
      !Number.isInteger(capacity) || capacity < 1 || capacity > 500) {
    return { success: false, error: "Enter a valid plan, country, currency, amount, duration and location capacity." };
  }

  const supabase = await createClient();
  const db = supabase as any;
  const { data: supported, error: supportedError } = await db.from("flutterwave_country_currencies")
    .select("currency_code").eq("country_code", countryCode).eq("currency_code", currencyCode).maybeSingle();
  if (supportedError || !supported) return { success: false, error: "That currency is not enabled for Flutterwave collections in this country." };

  const values = {
    tier, country_code: countryCode, currency_code: currencyCode, name,
    description: description || null, price_amount: amount,
    duration_days: durationDays, location_capacity: capacity, is_active: isActive,
  };
  const query = planId
    ? db.from("business_plans").update(values).eq("id", planId)
    : db.from("business_plans").upsert(values, { onConflict: "tier,country_code,currency_code" });
  const { data: saved, error } = await query.select("id").single();
  if (error || !saved) return { success: false, error: error?.message || "Could not save business plan." };

  await logAudit("save_business_plan_price", "business_plan", saved.id, {
    tier, countryCode, currencyCode, amount, durationDays, capacity, isActive, updatedBy: adminId,
  });
  revalidatePath("/admin/pricing");
  revalidatePath("/dashboard/businesses");
  return { success: true };
}