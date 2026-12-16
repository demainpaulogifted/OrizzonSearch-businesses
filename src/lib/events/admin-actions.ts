"use server";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { requireAdmin, logAudit } from "@/lib/admin/actions";

export async function approveEvent(eventId: string) {
  const adminId = await requireAdmin(["super_admin", "event_moderator"]);
  const db = (await createClient()) as any;
  const { data, error } = await db.from("events").update({ moderation_status: "approved", rejection_reason: null, reviewed_by: adminId, reviewed_at: new Date().toISOString() }).eq("id", eventId).eq("moderation_status", "pending_review").select("id").maybeSingle();
  if (error) return { success: false, error: error.message };
  if (!data) return { success: false, error: "Event was already reviewed or no longer exists." };
  await logAudit("approve_event", "event", eventId);
  revalidatePath("/admin/events"); revalidatePath("/events"); revalidatePath("/dashboard/events");
  return { success: true };
}

export async function rejectEvent(eventId: string, reason: string) {
  const adminId = await requireAdmin(["super_admin", "event_moderator"]);
  const cleanReason = reason.trim();
  if (cleanReason.length < 5 || cleanReason.length > 1000) return { success: false, error: "Enter a rejection reason of 5 to 1,000 characters." };
  const db = (await createClient()) as any;
  const { data, error } = await db.from("events").update({ moderation_status: "rejected", rejection_reason: cleanReason, reviewed_by: adminId, reviewed_at: new Date().toISOString() }).eq("id", eventId).eq("moderation_status", "pending_review").select("id").maybeSingle();
  if (error) return { success: false, error: error.message };
  if (!data) return { success: false, error: "Event was already reviewed or no longer exists." };
  await logAudit("reject_event", "event", eventId, { reason: cleanReason });
  revalidatePath("/admin/events"); revalidatePath("/events"); revalidatePath("/dashboard/events");
  return { success: true };
}