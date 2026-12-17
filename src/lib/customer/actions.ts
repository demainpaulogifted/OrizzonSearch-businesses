"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { initialActionState, type ActionState } from "@/lib/validation";

const idSchema = z.string().uuid();

export async function toggleSaveBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { saved?: boolean }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to save businesses." };
  const p = idSchema.safeParse(formData.get("businessId"));
  if (!p.success) return { ok: false, message: null, error: "Invalid business." };
  const supabase = await createClient();
  const { data: existing } = await supabase
    .from("saved_businesses")
    .select("user_id").eq("user_id", user.id).eq("business_id", p.data).maybeSingle();

  if (existing) {
    await supabase.from("saved_businesses").delete().eq("user_id", user.id).eq("business_id", p.data);
    revalidatePath("/biz");
    return { ok: true, message: "Removed from saved.", error: null, saved: false };
  }
  const { error } = await supabase.from("saved_businesses").insert({ user_id: user.id, business_id: p.data });
  if (error) return { ok: false, message: null, error: error.message };
  revalidatePath("/biz");
  return { ok: true, message: "Saved to your list.", error: null, saved: true };
}

export async function toggleFollowBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { following?: boolean }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to follow businesses." };
  const p = idSchema.safeParse(formData.get("businessId"));
  if (!p.success) return { ok: false, message: null, error: "Invalid business." };
  const supabase = await createClient();
  const { data: existing } = await supabase
    .from("business_follows")
    .select("user_id").eq("user_id", user.id).eq("business_id", p.data).maybeSingle();

  if (existing) {
    await supabase.from("business_follows").delete().eq("user_id", user.id).eq("business_id", p.data);
    revalidatePath("/biz");
    return { ok: true, message: "Unfollowed.", error: null, following: false };
  }
  const { error } = await supabase.from("business_follows").insert({ user_id: user.id, business_id: p.data });
  if (error) return { ok: false, message: null, error: error.message };
  revalidatePath("/biz");
  return { ok: true, message: "You're now following this business.", error: null, following: true };
}

const reviewSchema = z.object({
  businessId: z.string().uuid(),
  rating: z.coerce.number().int().min(1).max(5),
  title: z.string().trim().max(120).optional().or(z.literal("")),
  body: z.string().trim().min(10, "Tell us more about your experience.").max(2000),
});

export async function submitReview(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to write a review." };
  const parsed = reviewSchema.safeParse({
    businessId: formData.get("businessId"),
    rating: formData.get("rating"),
    title: formData.get("title"),
    body: formData.get("body"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };
  const supabase = await createClient();
  const { error } = await supabase.from("reviews").insert({
    business_id: parsed.data.businessId,
    author_id: user.id,
    rating: parsed.data.rating,
    title: parsed.data.title || null,
    body: parsed.data.body,
    moderation_status: "approved",
  });
  if (error) return { ok: false, message: null, error: error.message };
  const { data: bizRow } = await supabase.from("businesses").select("slug").eq("id", parsed.data.businessId).maybeSingle();
  revalidatePath(bizRow ? `/biz/${bizRow.slug}` : "/biz");
  return { ok: true, message: "Thanks! Your review is now live.", error: null };
}

export async function getMySavedBusinessIds(): Promise<Set<string>> {
  const user = await getCurrentUser();
  if (!user) return new Set();
  const supabase = await createClient();
  const { data } = await supabase.from("saved_businesses").select("business_id").eq("user_id", user.id);
  return new Set((data ?? []).map((d) => d.business_id));
}

export async function getMyFollowedBusinessIds(): Promise<Set<string>> {
  const user = await getCurrentUser();
  if (!user) return new Set();
  const supabase = await createClient();
  const { data } = await supabase.from("business_follows").select("business_id").eq("user_id", user.id);
  return new Set((data ?? []).map((d) => d.business_id));
}