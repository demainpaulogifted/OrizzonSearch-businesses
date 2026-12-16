"use server";

import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { requireAdmin, logAudit } from "@/lib/admin/actions";

async function moderateLocation(
  locationId: string,
  moderationStatus: "approved" | "rejected" | "suspended",
  reason?: string
) {
  await requireAdmin(["super_admin", "business_moderator"]);

  if (!/^[0-9a-f-]{36}$/i.test(locationId)) {
    return { success: false, error: "Invalid location." };
  }

  if (moderationStatus === "rejected" && (!reason || reason.trim().length < 5)) {
    return { success: false, error: "A rejection reason of at least 5 characters is required." };
  }

  const supabase = await createClient();
  const db = supabase as any;

  const { data: location, error: lookupError } = await db
    .from("business_locations")
    .select("id,business_id,name")
    .eq("id", locationId)
    .maybeSingle();

  if (lookupError || !location) {
    return { success: false, error: lookupError?.message || "Location not found." };
  }

  const publicationStatus = moderationStatus === "approved" ? "published" : "unpublished";

  const { error } = await db
    .from("business_locations")
    .update({
      moderation_status: moderationStatus,
      publication_status: publicationStatus,
    })
    .eq("id", locationId);

  if (error) return { success: false, error: error.message };

  await logAudit(
    `${moderationStatus}_business_location`,
    "business_location",
    locationId,
    { businessId: location.business_id, reason: reason?.trim() || null }
  );

  revalidatePath("/admin/listings");
  revalidatePath("/admin/businesses");
  revalidatePath("/dashboard/businesses");
  revalidatePath("/");

  return { success: true };
}

export async function approveLocation(id: string) {
  return moderateLocation(id, "approved");
}

export async function rejectLocation(id: string, reason: string) {
  return moderateLocation(id, "rejected", reason);
}

export async function suspendLocation(id: string, reason: string) {
  return moderateLocation(id, "suspended", reason);
}
