"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { uploadBusinessMedia } from "@/lib/storage";
import { isValidSlug, slugify } from "@/lib/slug";
import { initialActionState, type ActionState } from "@/lib/validation";

const basicSchema = z.object({
  name: z.string().trim().min(2, "Business name is required.").max(120),
  categoryId: z.string().uuid("Select a category."),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
  website: z.string().trim().url("Enter a valid URL.").optional().or(z.literal("")),
  description: z.string().trim().max(2000).optional().or(z.literal("")),
  tagline: z.string().trim().max(140).optional().or(z.literal("")),
  slug: z.string().refine(isValidSlug, "URL must be lowercase letters, numbers and hyphens."),
});

const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().length(2).optional().or(z.literal("")),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().max(80).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: z.coerce.number().min(-90).max(90).optional(),
  longitude: z.coerce.number().min(-180).max(180).optional(),
});

const seoSchema = z.object({
  keywords: z.string().trim().max(500).optional().or(z.literal("")),
  metaDescription: z.string().trim().max(200).optional().or(z.literal("")),
  facebook: z.string().trim().url().optional().or(z.literal("")),
  instagram: z.string().trim().url().optional().or(z.literal("")),
  twitter: z.string().trim().url().optional().or(z.literal("")),
  linkedin: z.string().trim().url().optional().or(z.literal("")),
  whatsapp: z.string().trim().url().optional().or(z.literal("")),
});

type DraftPayload = {
  step1: z.infer<typeof basicSchema>;
  logoFile?: { dataUrl: string; name: string; type: string };
  step2: z.infer<typeof locationSchema>;
  step3: z.infer<typeof seoSchema>;
  hours?: { weekday: number; opensAt: string; closesAt: string; isClosed: boolean }[];
};

// Real-time slug availability (used by wizard UI).
export async function checkSlugAvailability(slug: string): Promise<{ available: boolean; suggested?: string }> {
  if (!isValidSlug(slug)) return { available: false };
  const supabase = await createClient();
  const { data } = await supabase.from("businesses").select("id").eq("slug", slug).maybeSingle();
  if (!data) return { available: true };
  let n = 2;
  while (n < 100) {
    const candidate = `${slug}-${n}`;
    const { data: other } = await supabase.from("businesses").select("id").eq("slug", candidate).maybeSingle();
    if (!other) return { available: false, suggested: candidate };
    n++;
  }
  return { available: false };
}

// Persist wizard draft so interruptions don't lose data.
export async function saveDraft(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  const supabase = await createClient();
  const draftId = (formData.get("draftId") as string) || crypto.randomUUID();
  const payload = formData.get("payload") as string;
  if (!payload) return { ok: false, message: null, error: "Missing payload." };

  const { error } = await supabase
    .from("submission_drafts")
    .upsert({ id: draftId, owner_id: user.id, payload, updated_at: new Date().toISOString() });
  if (error) return { ok: false, message: null, error: error.message };

  return { ok: true, message: draftId, error: null };
}

// Final submit: creates business + location + keywords/hours/social.
// Returns { ok, message, businessId, locationId, slug } on success.
export async function submitBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { businessId?: string; locationId?: string; slug?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };

  let parsed: DraftPayload;
  try {
    parsed = JSON.parse(formData.get("payload") as string);
  } catch {
    return { ok: false, message: null, error: "Invalid submission data. Please refresh and try again." };
  }

  const step1 = basicSchema.safeParse(parsed.step1);
  const step2 = locationSchema.safeParse(parsed.step2);
  const step3 = seoSchema.safeParse(parsed.step3);
  if (!step1.success || !step2.success || !step3.success) {
    const msg = [step1.error?.issues[0]?.message, step2.error?.issues[0]?.message, step3.error?.issues[0]?.message]
      .filter(Boolean).join("; ");
    return { ok: false, message: null, error: msg || "Please review the form." };
  }

  const supabase = await createClient();
  const slugCheck = await checkSlugAvailability(step1.data.slug);
  if (!slugCheck.available) {
    return { ok: false, message: null, error: `URL "${step1.data.slug}" is taken${slugCheck.suggested ? ` - try ${slugCheck.suggested}` : ""}.` };
  }

  let logoUrl: string | null = null;
  if (parsed.logoFile) {
    try {
      const blob = await (await fetch(parsed.logoFile.dataUrl)).blob();
      const r = await uploadBusinessMedia(user.id, "pending", blob, parsed.logoFile.name, parsed.logoFile.type);
      logoUrl = r.url;
    } catch (e) {
      return { ok: false, message: null, error: `Logo upload failed: ${(e as Error).message}` };
    }
  }

  // Insert business (Phase 4 will attach payment flow before publication).
  const { data: biz, error: bizErr } = await supabase
    .from("businesses")
    .insert({
      owner_id: user.id,
      name: step1.data.name,
      slug: step1.data.slug,
      description: step1.data.description || null,
      tagline: step1.data.tagline || null,
      category_id: step1.data.categoryId,
      primary_phone: step1.data.phone || null,
      website: step1.data.website || null,
      logo_url: logoUrl,
      meta_description: step3.data.metaDescription || null,
      submission_status: "submitted",
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (bizErr || !biz) return { ok: false, message: null, error: bizErr?.message || "Failed to create business." };

  // Insert primary location (status independent of business status).
  const { data: loc, error: locErr } = await supabase
    .from("business_locations")
    .insert({
      business_id: biz.id,
      name: step2.data.locationName,
      slug: `${step1.data.slug}-${slugify(step2.data.locationName || step2.data.city || "main")}`,
      country_code: step2.data.countryCode || null,
      state_region: step2.data.stateRegion || null,
      city: step2.data.city || null,
      address_line1: step2.data.addressLine1 || null,
      postal_code: step2.data.postalCode || null,
      latitude: step2.data.latitude ?? null,
      longitude: step2.data.longitude ?? null,
      is_primary: true,
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (locErr || !loc) return { ok: false, message: null, error: locErr?.message || "Failed to create location." };

  // Keywords
  const kw = (step3.data.keywords || "").split(",").map((s) => s.trim()).filter(Boolean).slice(0, 50);
  if (kw.length) {
    await supabase.from("business_keywords").insert(kw.map((k) => ({ business_id: biz.id, keyword: k })));
  }

  // Hours
  if (parsed.hours?.length) {
    await supabase.from("operating_hours").insert(
      parsed.hours
        .filter((h) => typeof h.weekday === "number")
        .map((h) => ({
          business_id: biz.id,
          weekday: h.weekday,
          opens_at: h.isClosed ? null : h.opensAt || null,
          closes_at: h.isClosed ? null : h.closesAt || null,
          is_closed: !!h.isClosed,
        }))
    );
  }

  // Social
  const socialRows = [
    { p: "facebook", v: step3.data.facebook },
    { p: "instagram", v: step3.data.instagram },
    { p: "twitter", v: step3.data.twitter },
    { p: "linkedin", v: step3.data.linkedin },
    { p: "whatsapp", v: step3.data.whatsapp },
    { p: "website", v: step1.data.website },
  ].filter((r) => r.v);
  if (socialRows.length) {
    await supabase.from("social_links").insert(
      socialRows.map((r) => ({ business_id: biz.id, platform: r.p, url: r.v }))
    );
  }

  // Clean up draft.
  await supabase.from("submission_drafts").delete().eq("id", formData.get("draftId"));

  revalidatePath("/dashboard/businesses");
  return {
    ok: true,
    message: "Business submitted for review. You'll be notified when it's approved.",
    error: null,
    businessId: biz.id,
    locationId: loc.id,
    slug: step1.data.slug,
  };
}

// Helper for wizard UI: fetch draft by id.
export async function loadDraft(draftId: string | null) {
  if (!draftId) return null;
  const supabase = await createClient();
  const { data } = await supabase.from("submission_drafts").select("payload").eq("id", draftId).maybeSingle();
  return data?.payload ?? null;
}

// Create a draft row on first visit so subsequent saveDraft upserts succeed.
export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();
  const id = draftId || crypto.randomUUID();
  await supabase.from("submission_drafts").upsert(
    { id, owner_id: user.id, payload: "{}" },
    { onConflict: "id", ignoreDuplicates: true }
  );
  return id;
}