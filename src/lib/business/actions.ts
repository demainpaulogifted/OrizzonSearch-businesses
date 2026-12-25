"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getCurrentUser } from "@/lib/auth/guards";
import { uploadBusinessMedia } from "@/lib/storage";
import { isValidSlug, slugify } from "@/lib/slug";
import { normalizeUrl, normalizeWhatsAppUrl } from "@/lib/utils";
import type { ActionState } from "@/lib/validation";
import { randomUUID } from "node:crypto";
import { getFlutterwaveConfig, initializeFlutterwavePayment, type FlutterwaveConfig } from "@/lib/payments/flutterwave";

const basicSchema = z.object({
  name: z.string().trim().min(2, "Business name is required.").max(120),
  categoryId: z.string().uuid("Select a category."),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
  website: z.string().trim().url("Enter a valid website URL, e.g. https://yourbusiness.com").optional().or(z.literal("")),
  description: z.string().trim().max(2000).optional().or(z.literal("")),
  tagline: z.string().trim().max(140).optional().or(z.literal("")),
  slug: z.string().refine(isValidSlug, "URL must be lowercase letters, numbers and hyphens."),
  subcategories: z.array(z.string().uuid()).max(60).optional().default([]),
  customSubcategories: z.array(z.string().trim().min(1).max(120)).max(30).optional().default([]),
  services: z.array(z.string().trim().min(1).max(120)).max(80).optional().default([]),
  specializations: z.array(z.string().trim().min(1).max(120)).max(80).optional().default([]),
});

const optionalCoord = (min: number, max: number) =>
  z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(min).max(max).optional());

const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().trim().length(2, "Choose the business country.").transform((v) => v.toUpperCase()),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().min(1, "City is required.").max(80),
  district: z.string().trim().max(120).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  addressLine2: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: optionalCoord(-90, 90),
  longitude: optionalCoord(-180, 180),
  formattedAddress: z.string().trim().max(500).optional().or(z.literal("")),
  placeId: z.string().trim().max(200).optional().or(z.literal("")),
  locationSource: z.enum(["manual", "osm", "google", "device", "import"]).default("manual"),
  locationAccuracy: z.enum(["rooftop", "building", "street", "locality", "approximate"]).optional().or(z.literal("")),
}).superRefine((v, ctx) => {
  if ((v.latitude == null) !== (v.longitude == null)) {
    ctx.addIssue({ code: "custom", path: ["latitude"], message: "Provide both latitude and longitude, or leave both empty." });
  }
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
  logoFile?: { dataUrl?: string; path?: string; url?: string; name?: string; type?: string };
  step2: z.infer<typeof locationSchema>;
  step3: z.infer<typeof seoSchema>;
  hours?: { weekday: number; opensAt: string; closesAt: string; isClosed: boolean }[];
};

// Media reference sent by the wizard. Preferred: already uploaded to Storage by the
// browser (path + public URL). Legacy fallback: a small inline data URL.
type MediaInput = { name?: string; type?: string; path?: string; url?: string; dataUrl?: string };
type ResolvedMedia = { url: string; path: string; name: string; type: string };

async function resolveMedia(userId: string, input: MediaInput | undefined, label: string): Promise<ResolvedMedia> {
  if (!input) throw new Error(`${label} is required.`);
  const name = input.name || label;
  const type = input.type || "image/jpeg";
  if (input.path && input.url) {
    if (!input.path.startsWith(`${userId}/`)) {
      throw new Error(`${label} is not in your uploads. Please upload it again.`);
    }
    if (!/^https:\/\//i.test(input.url)) {
      throw new Error(`${label} has an invalid URL. Please upload it again.`);
    }
    return { url: input.url, path: input.path, name, type };
  }
  if (input.dataUrl) {
    const blob = await (await fetch(input.dataUrl)).blob();
    const r = await uploadBusinessMedia(userId, "pending", blob, name, type);
    return { url: r.url, path: r.path, name, type };
  }
  throw new Error(`${label} is missing. Please upload it again.`);
}

/** Public-facing: returns the active listing fee for a country so the wizard can show it before checkout. */
export async function getListingFee(countryCode: string): Promise<{
  ok: boolean;
  amount?: number;
  currency?: string;
  error?: string;
}> {
  if (!countryCode || countryCode.length !== 2) {
    return { ok: false, error: "Invalid country." };
  }
  const supabase = await createClient();
  const { data: fee, error } = await supabase
    .from("listing_fee_prices")
    .select("amount, currency_code")
    .eq("country_code", countryCode.toUpperCase())
    .eq("is_active", true)
    .maybeSingle();

  if (error) {
    console.error("[getListingFee]", error);
    return { ok: false, error: "Could not load listing fee." };
  }
  if (!fee || Number(fee.amount) <= 0) {
    return { ok: false, error: "A listing fee has not been configured for this country yet. Please contact support." };
  }
  return {
    ok: true,
    amount: Number(fee.amount),
    currency: fee.currency_code,
  };
}

export async function checkSlugAvailability(slug: string): Promise<{ available: boolean; suggested?: string }> {
  if (!isValidSlug(slug)) return { available: false };
  try {
    const supabase = createAdminClient();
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
  } catch (e) {
    // Never block the wizard on an infra hiccup; the DB unique constraint still guards duplicates.
    console.error("[checkSlugAvailability]", e);
    return { available: true };
  }
}

// Persist wizard draft so interruptions don't lose data.
export async function saveDraft(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  const supabase = await createClient();
  const draftId = (formData.get("draftId") as string) || randomUUID();
  const raw = formData.get("payload");
  if (typeof raw !== "string" || !raw) return { ok: false, message: null, error: "Missing payload." };
  let payload: unknown;
  try {
    payload = JSON.parse(raw);
  } catch {
    return { ok: false, message: null, error: "Invalid draft payload." };
  }

  const { error } = await supabase
    .from("submission_drafts")
    .upsert({ id: draftId, owner_id: user.id, payload, updated_at: new Date().toISOString() });
  if (error) return { ok: false, message: null, error: error.message };

  return { ok: true, message: draftId, error: null };
}

// Final submit: creates business + location + keywords/hours/social.
// Media arrives as Storage references (uploaded by the browser), keeping this
// server action's payload tiny so it never hits the server-action body limit.
export async function submitBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { businessId?: string; locationId?: string; slug?: string; paymentUrl?: string; errorStep?: number }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };

  let parsed: DraftPayload;
  try {
    parsed = JSON.parse(formData.get("payload") as string);
  } catch {
    return { ok: false, message: null, error: "Invalid submission data. Please refresh and try again." };
  }

  // Normalize user-typed links before validation: "myshop.com" -> "https://myshop.com",
  // and WhatsApp phone numbers -> https://wa.me/<digits>.
  if (parsed.step1 && typeof parsed.step1.website === "string") {
    parsed.step1.website = normalizeUrl(parsed.step1.website);
  }
  if (parsed.step3) {
    for (const key of ["facebook", "instagram", "twitter", "linkedin"] as const) {
      const v = parsed.step3[key];
      if (typeof v === "string") parsed.step3[key] = normalizeUrl(v);
    }
    if (typeof parsed.step3.whatsapp === "string") {
      parsed.step3.whatsapp = normalizeWhatsAppUrl(parsed.step3.whatsapp);
    }
  }

  const step1 = basicSchema.safeParse(parsed.step1);
  const step2 = locationSchema.safeParse(parsed.step2);
  const step3 = seoSchema.safeParse(parsed.step3);
  if (!step1.success || !step2.success || !step3.success) {
    const labels: Record<string, string> = {
      name: "Business name", categoryId: "Category", phone: "Phone", website: "Website",
      description: "Description", tagline: "Tagline", slug: "Public URL",
      locationName: "Location name", countryCode: "Country", stateRegion: "State / region",
      city: "City", addressLine1: "Street address", postalCode: "Postal code",
      latitude: "Latitude", longitude: "Longitude",
      district: "District", addressLine2: "Address line 2",
      formattedAddress: "Formatted address", placeId: "Place ID",
      locationSource: "Location source", locationAccuracy: "Location accuracy",
      keywords: "Keywords", metaDescription: "Meta description",
      facebook: "Facebook URL", instagram: "Instagram URL", twitter: "X / Twitter URL",
      linkedin: "LinkedIn URL", whatsapp: "WhatsApp",
    };
    const problems: { step: number; msg: string }[] = [];
    if (!step1.success) {
      const issue = step1.error.issues[0];
      problems.push({ step: 1, msg: `${labels[String(issue?.path?.[0] ?? "")] ?? "Basic info"}: ${issue?.message ?? "Please review this field."}` });
    }
    if (!step2.success) {
      const issue = step2.error.issues[0];
      problems.push({ step: 2, msg: `${labels[String(issue?.path?.[0] ?? "")] ?? "Location"}: ${issue?.message ?? "Please review this field."}` });
    }
    if (!step3.success) {
      const issue = step3.error.issues[0];
      problems.push({ step: 3, msg: `${labels[String(issue?.path?.[0] ?? "")] ?? "SEO & social links"}: ${issue?.message ?? "Please review this field."}` });
    }
    return {
      ok: false,
      message: null,
      error: problems.map((p) => p.msg).join(" ") || "Please review the form.",
      errorStep: problems[0]?.step ?? 1,
    };
  }

  // Trusted paid submission: the user is already authenticated above and owner_id is
  // always set to their own id below, so write with the service role. This prevents
  // hardened RLS on businesses/locations from blocking a legitimate owner's listing.
  const supabase = createAdminClient();
  const db = supabase as any;
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address before payment." };

  const countryCode = step2.data.countryCode;
  const { data: fee, error: feeError } = await db
    .from("listing_fee_prices")
    .select("id, country_code, currency_code, amount")
    .eq("country_code", countryCode)
    .eq("is_active", true)
    .maybeSingle();
  if (feeError || !fee || Number(fee.amount) <= 0) {
    return { ok: false, message: null, error: "A listing fee has not been configured for this country yet. Please contact support." };
  }

  const { data: supportedCurrency } = await db
    .from("flutterwave_country_currencies")
    .select("currency_code")
    .eq("country_code", countryCode)
    .eq("currency_code", fee.currency_code)
    .maybeSingle();
  if (!supportedCurrency) {
    return { ok: false, message: null, error: "The configured listing currency is not enabled for Flutterwave collections in this country." };
  }

  const { data: gateway } = await db
    .from("payment_gateways")
    .select("id")
    .eq("provider", "flutterwave")
    .eq("country_code", countryCode)
    .eq("is_enabled", true)
    .maybeSingle();
  if (!gateway) {
    return { ok: false, message: null, error: "Flutterwave is not enabled for this country yet." };
  }

  const slugCheck = await checkSlugAvailability(step1.data.slug);
  if (!slugCheck.available) {
    return { ok: false, message: null, error: `URL "${step1.data.slug}" is taken${slugCheck.suggested ? ` - try ${slugCheck.suggested}` : ""}.` };
  }

  const anyParsed = parsed as any;
  const profileInput = (anyParsed.logoFile || anyParsed.profilePicture || anyParsed.media?.profilePicture) as MediaInput | undefined;
  const bannerInput = (anyParsed.bannerFile || anyParsed.media?.banner) as MediaInput | undefined;
  const storefrontInputs = ((anyParsed.storefrontFiles || anyParsed.media?.storefront) as MediaInput[] | undefined) || [];

  if (!profileInput) return { ok: false, message: null, error: "Profile picture is required." };
  if (!bannerInput) return { ok: false, message: null, error: "Profile banner is required." };
  if (storefrontInputs.length < 3 || storefrontInputs.length > 5) {
    return { ok: false, message: null, error: "Add between 3 and 5 storefront photos or videos." };
  }

  let logo: ResolvedMedia;
  let cover: ResolvedMedia;
  const uploadedStorefront: ResolvedMedia[] = [];
  try {
    logo = await resolveMedia(user.id, profileInput, "Profile picture");
    cover = await resolveMedia(user.id, bannerInput, "Profile banner");
    for (const f of storefrontInputs) {
      uploadedStorefront.push(await resolveMedia(user.id, f, `Storefront media${f?.name ? ` (${f.name})` : ""}`));
    }
  } catch (e) {
    return { ok: false, message: null, error: (e as Error).message };
  }

  let flutterwaveConfig: FlutterwaveConfig | null = null;
  try {
    flutterwaveConfig = await getFlutterwaveConfig(countryCode);
  } catch (e) {
    console.error("[Flutterwave config error]", e);
    return { ok: false, message: null, error: "Could not read payment settings. Please try again or contact support." };
  }
  if (!flutterwaveConfig) {
    return { ok: false, message: null, error: "Flutterwave credentials are not fully configured for this country." };
  }

  const txRef = `ORZ-LIST-${randomUUID()}`;
  let paymentUrl: string;
  try {
    const checkout = await initializeFlutterwavePayment(
      flutterwaveConfig,
      Number(fee.amount),
      fee.currency_code,
      user.email,
      txRef
    );
    paymentUrl = checkout.link;
    if (!paymentUrl || !/^https:\/\//i.test(paymentUrl)) throw new Error("Invalid checkout link");
  } catch (err: any) {
    const detail = err?.message || String(err);
    console.error("[Flutterwave init error]", detail);
    return { ok: false, message: null, error: `Could not initialize Flutterwave checkout: ${detail}` };
  }

  // Insert business (payment completes before publication).
  const { data: biz, error: bizErr } = await supabase
    .from("businesses")
    .insert({
      owner_id: user.id,
      name: step1.data.name,
      slug: step1.data.slug,
      description: step1.data.description || null,
      tagline: step1.data.tagline || null,
      category_id: step1.data.categoryId,
      subcategories: step1.data.customSubcategories ?? [],
      services: step1.data.services ?? [],
      specializations: step1.data.specializations ?? [],
      primary_phone: step1.data.phone || null,
      website: step1.data.website || null,
      logo_url: logo.url,
      cover_image_url: cover.url,
      meta_description: step3.data.metaDescription || null,
      submission_status: "payment_pending",
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (bizErr || !biz) return { ok: false, message: null, error: bizErr?.message || "Failed to create business." };

  const selectedSubcategoryIds = step1.data.subcategories ?? [];
  if (selectedSubcategoryIds.length) {
    const { error: subcategoryMapError } = await supabase
      .from("business_subcategory_map")
      .insert(selectedSubcategoryIds.map((subcategoryId) => ({
        business_id: biz.id,
        subcategory_id: subcategoryId,
      })));
    if (subcategoryMapError) {
      await supabase.from("businesses").delete().eq("id", biz.id);
      return { ok: false, message: null, error: "Could not save selected subcategories: " + subcategoryMapError.message };
    }
  }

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
      district: step2.data.district || null,
      address_line1: step2.data.addressLine1 || null,
      address_line2: step2.data.addressLine2 || null,
      postal_code: step2.data.postalCode || null,
      latitude: step2.data.latitude ?? null,
      longitude: step2.data.longitude ?? null,
      formatted_address: step2.data.formattedAddress || null,
      place_id: step2.data.placeId || null,
      location_source: step2.data.locationSource,
      location_accuracy: step2.data.locationAccuracy || null,
      is_primary: true,
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (locErr || !loc) return { ok: false, message: null, error: locErr?.message || "Failed to create location." };

  // Storefront gallery (3-5 images/videos)
  if (uploadedStorefront.length) {
    await supabase.from("business_media").insert(
      uploadedStorefront.map((m, i) => ({
        business_id: biz.id,
        kind: m.type.startsWith("video/") ? "video" : "image",
        category: "storefront",
        storage_path: m.path,
        public_url: m.url,
        title: m.name,
        sort_order: i,
      }))
    );
    // Also store logo + banner in media table for gallery UIs
    await supabase.from("business_media").insert([
      {
        business_id: biz.id,
        kind: "image",
        category: "logo",
        storage_path: logo.path,
        public_url: logo.url,
        title: "Profile picture",
        sort_order: -2,
      },
      {
        business_id: biz.id,
        kind: "image",
        category: "cover",
        storage_path: cover.path,
        public_url: cover.url,
        title: "Profile banner",
        sort_order: -1,
      },
    ]);
  }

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

  // Persist the immutable price/currency snapshot before returning the checkout URL.
  const { error: transactionError } = await db.from("transactions").insert({
    user_id: user.id,
    business_id: biz.id,
    business_location_id: loc.id,
    transaction_type: "listing_fee",
    gateway_id: gateway.id,
    gateway_transaction_id: txRef,
    amount: Number(fee.amount),
    currency: fee.currency_code,
    payment_status: "pending",
    metadata: {
      country_code: countryCode,
      listing_fee_price_id: fee.id,
      price_snapshot_amount: Number(fee.amount),
      currency_snapshot: fee.currency_code,
    },
  });
  if (transactionError) {
    await db.from("businesses").delete().eq("id", biz.id);
    return { ok: false, message: null, error: "Could not create the payment record. Your saved draft is still available; please try again." };
  }

  // Clean up draft only after everything succeeded.
  const usedDraftId = formData.get("draftId");
  if (typeof usedDraftId === "string" && usedDraftId) {
    await supabase.from("submission_drafts").delete().eq("id", usedDraftId).eq("owner_id", user.id);
  }

  revalidatePath("/dashboard/businesses");
  return {
    ok: true,
    message: "Your business details are saved. Complete the listing payment to submit it for review.",
    error: null,
    businessId: biz.id,
    locationId: loc.id,
    slug: step1.data.slug,
    paymentUrl,
  };
}

// Helper for wizard UI: fetch draft by id.
export async function loadDraft(draftId: string | null): Promise<Record<string, unknown> | null> {
  if (!draftId) return null;
  const supabase = await createClient();
  const { data } = await supabase.from("submission_drafts").select("payload").eq("id", draftId).maybeSingle();
  const payload = data?.payload;
  if (!payload) return null;
  if (typeof payload === "string") { try { return JSON.parse(payload); } catch { return null; } }
  return payload as Record<string, unknown>;
}

// Resolve the draft to work on. Reuses the caller's draft when the id belongs to them,
// otherwise resumes their most recent draft, and only then creates a fresh one.
// This is what makes "your progress is preserved" actually true across refreshes.
export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();

  if (draftId) {
    const { data: owned } = await supabase
      .from("submission_drafts")
      .select("id")
      .eq("id", draftId)
      .eq("owner_id", user.id)
      .maybeSingle();
    if (owned?.id) return owned.id;
  }

  const { data: latest } = await supabase
    .from("submission_drafts")
    .select("id")
    .eq("owner_id", user.id)
    .order("updated_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (latest?.id) return latest.id;

  const id = randomUUID();
  await supabase
    .from("submission_drafts")
    .upsert({ id, owner_id: user.id, payload: {} }, { onConflict: "id", ignoreDuplicates: true });
  return id;
}

export async function retryListingPayment(businessId: string): Promise<{ ok: boolean; message: string | null; error: string | null; paymentUrl?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address before payment." };
  const supabase = createAdminClient();
  const { data: biz } = await supabase.from("businesses").select("id, name, owner_id, submission_status").eq("id", businessId).maybeSingle();
  if (!biz || biz.owner_id !== user.id) return { ok: false, message: null, error: "Business not found." };
  if (biz.submission_status !== "payment_pending") return { ok: false, message: null, error: "This business does not have a pending listing payment." };
  const { data: loc } = await supabase.from("business_locations").select("id, country_code").eq("business_id", businessId).eq("is_primary", true).maybeSingle();
  const countryCode = loc?.country_code;
  if (!loc || !countryCode) return { ok: false, message: null, error: "Business location is missing a country." };
  const { data: fee } = await supabase.from("listing_fee_prices").select("id, currency_code, amount").eq("country_code", countryCode).eq("is_active", true).maybeSingle();
  if (!fee || Number(fee.amount) <= 0) return { ok: false, message: null, error: "A listing fee has not been configured for this country yet. Please contact support." };
  const { data: gateway } = await supabase.from("payment_gateways").select("id").eq("provider", "flutterwave").eq("country_code", countryCode).eq("is_enabled", true).maybeSingle();
  if (!gateway) return { ok: false, message: null, error: "Flutterwave is not enabled for this country yet." };
  const config = await getFlutterwaveConfig(countryCode);
  if (!config) return { ok: false, message: null, error: "Flutterwave credentials are not fully configured. Please contact support." };
  const txRef = `ORZ-LIST-${randomUUID()}`;
  let paymentUrl: string;
  try {
    const checkout = await initializeFlutterwavePayment(config, Number(fee.amount), fee.currency_code, user.email, txRef);
    paymentUrl = checkout.link;
    if (!paymentUrl) throw new Error("Invalid checkout link");
  } catch (e) { return { ok: false, message: null, error: `Could not start Flutterwave checkout: ${(e as Error).message}` }; }
  const { error: transactionError } = await supabase.from("transactions").insert({
    user_id: user.id, business_id: biz.id, business_location_id: loc.id, transaction_type: "listing_fee",
    gateway_id: gateway.id, gateway_transaction_id: txRef, amount: Number(fee.amount), currency: fee.currency_code,
    payment_status: "pending",
    metadata: { country_code: countryCode, listing_fee_price_id: fee.id, price_snapshot_amount: Number(fee.amount), currency_snapshot: fee.currency_code, retry: true },
  });
  if (transactionError) return { ok: false, message: null, error: `Could not create the payment record: ${transactionError.message}` };
  return { ok: true, message: "Redirecting to Flutterwave checkout.", error: null, paymentUrl };
}