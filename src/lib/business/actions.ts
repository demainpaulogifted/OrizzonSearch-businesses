"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { getCurrentUser } from "@/lib/auth/guards";
import { uploadBusinessMedia } from "@/lib/storage";
import { isValidSlug, slugify } from "@/lib/slug";
import { initialActionState, type ActionState } from "@/lib/validation";
import { randomUUID } from "node:crypto";
import { getFlutterwaveConfig, initializeFlutterwavePayment } from "@/lib/payments/flutterwave";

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
  countryCode: z.string().length(2, "Choose the business country."),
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
export async function submitBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { businessId?: string; locationId?: string; slug?: string; paymentUrl?: string }> {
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

  const flutterwaveConfig = await getFlutterwaveConfig(countryCode);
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

  const slugCheck = await checkSlugAvailability(step1.data.slug);
  if (!slugCheck.available) {
    return { ok: false, message: null, error: `URL "${step1.data.slug}" is taken${slugCheck.suggested ? ` - try ${slugCheck.suggested}` : ""}.` };
  }

  type MediaFile = { dataUrl: string; name: string; type: string };
  const anyParsed = parsed as any;
  const profileFile = (anyParsed.logoFile || anyParsed.profilePicture) as MediaFile | undefined;
  const bannerFile = anyParsed.bannerFile as MediaFile | undefined;
  const storefrontFiles = (anyParsed.storefrontFiles as MediaFile[] | undefined) || [];

  if (!profileFile) {
    return { ok: false, message: null, error: "Profile picture is required." };
  }
  if (!bannerFile) {
    return { ok: false, message: null, error: "Profile banner is required." };
  }
  if (storefrontFiles.length < 3 || storefrontFiles.length > 5) {
    return { ok: false, message: null, error: "Add between 3 and 5 storefront photos or videos." };
  }

  let logoUrl: string | null = null;
  let coverUrl: string | null = null;
  const uploadedStorefront: { url: string; path: string; type: string; name: string }[] = [];

  try {
    const blob = await (await fetch(profileFile.dataUrl)).blob();
    const r = await uploadBusinessMedia(user.id, "pending", blob, profileFile.name, profileFile.type);
    logoUrl = r.url;
  } catch (e) {
    return { ok: false, message: null, error: `Profile picture upload failed: ${(e as Error).message}` };
  }

  try {
    const blob = await (await fetch(bannerFile.dataUrl)).blob();
    const r = await uploadBusinessMedia(user.id, "pending", blob, bannerFile.name, bannerFile.type);
    coverUrl = r.url;
  } catch (e) {
    return { ok: false, message: null, error: `Banner upload failed: ${(e as Error).message}` };
  }

  for (const f of storefrontFiles) {
    try {
      const blob = await (await fetch(f.dataUrl)).blob();
      const r = await uploadBusinessMedia(user.id, "pending", blob, f.name, f.type);
      uploadedStorefront.push({ url: r.url, path: r.path, type: f.type, name: f.name });
    } catch (e) {
      return { ok: false, message: null, error: `Storefront media upload failed (${f.name}): ${(e as Error).message}` };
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
      cover_image_url: coverUrl,
      meta_description: step3.data.metaDescription || null,
      submission_status: "payment_pending",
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
        storage_path: "logo",
        public_url: logoUrl as string,
        title: "Profile picture",
        sort_order: -2,
      },
      {
        business_id: biz.id,
        kind: "image",
        category: "cover",
        storage_path: "cover",
        public_url: coverUrl as string,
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
  // Clean up draft.
  await supabase.from("submission_drafts").delete().eq("id", formData.get("draftId"));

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

// Create a draft row on first visit so subsequent saveDraft upserts succeed.
export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();
  const id = draftId || randomUUID();
  await supabase.from("submission_drafts").upsert({ id, owner_id: user.id, payload: {} }, { onConflict: "id", ignoreDuplicates: true });
  return id;
}
export async function retryListingPayment(businessId: string): Promise<{ ok: boolean; message: string | null; error: string | null; paymentUrl?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address before payment." };
  const supabase = await createClient();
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



