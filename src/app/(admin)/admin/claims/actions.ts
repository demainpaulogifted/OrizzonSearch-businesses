"use server";

import { revalidatePath } from "next/cache";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { createAdminClient } from "@/lib/supabase/admin";

async function requireAdmin() {
  const user = await getCurrentUser();
  if (!user || !(await getIsAdmin(user))) throw new Error("Forbidden");
  return user;
}

export async function approveClaim(formData: FormData) {
  const user = await requireAdmin();
  const id = String(formData.get("claim_id") ?? "");
  const admin = createAdminClient();
  const { data: claim } = await admin.from("business_claims").select("id,business_id,status").eq("id", id).maybeSingle();
  if (!claim || claim.status !== "pending") { revalidatePath("/admin/claims"); return; }
  await admin.from("business_claims")
    .update({ status: "approved", reviewed_at: new Date().toISOString(), reviewed_by: user.id })
    .eq("id", id);
  await admin.from("businesses").update({ claim_status: "claimed" }).eq("id", claim.business_id);
  revalidatePath("/admin/claims");
}

export async function rejectClaim(formData: FormData) {
  const user = await requireAdmin();
  const id = String(formData.get("claim_id") ?? "");
  const notes = String(formData.get("admin_notes") ?? "").trim() || null;
  const admin = createAdminClient();
  await admin.from("business_claims")
    .update({ status: "rejected", admin_notes: notes, reviewed_at: new Date().toISOString(), reviewed_by: user.id })
    .eq("id", id).eq("status", "pending");
  revalidatePath("/admin/claims");
}