"use server";

import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { clampRadius, haversineKm } from "@/lib/geo";

const searchSchema = z.object({
  q: z.string().trim().max(120).optional(),
  categoryId: z.string().uuid().optional(),
  location: z.string().trim().max(80).optional(),
  country: z.string().length(2).optional(),
  nearMeLat: z.coerce.number().min(-90).max(90).optional(),
  nearMeLng: z.coerce.number().min(-180).max(180).optional(),
  radiusKm: z.coerce.number().optional(),
  verifiedOnly: z.coerce.boolean().optional(),
  openNow: z.coerce.boolean().optional(),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(50).default(12),
});

export type SearchInput = z.infer<typeof searchSchema>;
export type SearchResult = {
  id: string; name: string; slug: string; tagline: string | null;
  logoUrl: string | null; coverImageUrl: string | null; createdAt: string | null; categoryName: string | null;
  verificationStatus: string; city: string | null; country: string | null;
  latitude: number | null; longitude: number | null; distanceKm: number | null;
  rating: number; reviewCount: number;
};
export type SearchOutput = { items: SearchResult[]; total: number; page: number; pageSize: number; input: SearchInput };

type SearchRow = {
  id: string; name: string; slug: string; tagline: string | null; logo_url: string | null;
  cover_image_url: string | null; verification_status: string; created_at?: string | null;
  business_categories: { name?: string } | null;
  primary_location: { city?: string | null; state_region?: string | null; country_code?: string | null; latitude?: number | null; longitude?: number | null }[];
  reviews?: { rating: number; moderation_status?: string }[];
  operating_hours?: { weekday: number; opens_at: string | null; closes_at: string | null; is_closed: boolean }[];
};

export async function searchBusinesses(raw: unknown): Promise<SearchOutput> {
  const parsed = searchSchema.safeParse(raw);
  const input: SearchInput = parsed.success ? parsed.data : { page: 1, pageSize: 12 };
  const supabase = await createClient();
  const hasNearMe = Number.isFinite(input.nearMeLat) && Number.isFinite(input.nearMeLng);
  const radius = hasNearMe ? clampRadius(input.radiusKm) : null;

  let query = supabase.from("businesses").select(`
    id, name, slug, tagline, logo_url, cover_image_url, verification_status, created_at,
    business_categories(name),
    primary_location:business_locations!inner(city, state_region, country_code, latitude, longitude),
    reviews(rating, moderation_status),
    operating_hours(weekday, opens_at, closes_at, is_closed)
  `)
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("primary_location.is_primary", true)
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved");

  if (input.categoryId) query = query.eq("category_id", input.categoryId);
  if (input.country) query = query.eq("primary_location.country_code", input.country.toUpperCase());
  if (input.verifiedOnly) query = query.eq("verification_status", "verified");
  if (input.q) query = query.textSearch("search_vector", input.q, { type: "plain" });

  // Fetch a bounded candidate set before distance filtering so nearby results are
  // not incorrectly paginated before the radius calculation.
  const dataRows: unknown[] = [];
  const pageSize = 500;
  let queryError: { message: string } | null = null;

  for (let from = 0; ; from += pageSize) {
    const { data: batch, error } = await query
      .order("created_at", { ascending: false })
      .range(from, from + pageSize - 1);

    if (error) {
      queryError = error;
      break;
    }

    const rows = batch ?? [];
    dataRows.push(...rows);
    if (rows.length < pageSize) break;
  }

  const data = dataRows as SearchRow[];
  const error = queryError;
  if (error) {
    console.warn("[search] query failed:", error.message);
    return { items: [], total: 0, page: input.page, pageSize: input.pageSize, input };
  }

  const needle = input.location?.trim().toLocaleLowerCase();
  const now = new Date();
  const weekday = now.getUTCDay();
  const time = `${String(now.getUTCHours()).padStart(2, "0")}:${String(now.getUTCMinutes()).padStart(2, "0")}:00`;

  let items: SearchResult[] = (data ?? []).flatMap((r) => {
    const loc = r.primary_location?.[0];
    if (!loc) return [];
    if (needle) {
      const haystack = [loc.city, loc.state_region, loc.country_code, r.name].filter(Boolean).join(" ").toLocaleLowerCase();
      if (!haystack.includes(needle)) return [];
    }
    if (input.openNow) {
      const open = (r.operating_hours ?? []).some((h) =>
        h.weekday === weekday && !h.is_closed && !!h.opens_at && !!h.closes_at &&
        h.opens_at <= time && h.closes_at >= time
      );
      if (!open) return [];
    }
    let distance: number | null = null;
    if (hasNearMe && loc.latitude != null && loc.longitude != null) {
      distance = haversineKm(input.nearMeLat!, input.nearMeLng!, loc.latitude, loc.longitude);
      if (radius !== null && distance > radius) return [];
    } else if (hasNearMe) {
      return [];
    }
    const approvedReviews = (r.reviews ?? []).filter((x) => x.moderation_status === "approved" && typeof x.rating === "number");
    const rating = approvedReviews.length
      ? approvedReviews.reduce((sum, x) => sum + x.rating, 0) / approvedReviews.length : 0;
    return [{
      id: r.id, name: r.name, slug: r.slug, tagline: r.tagline,
      logoUrl: r.logo_url, coverImageUrl: r.cover_image_url, createdAt: r.created_at ?? null,
      categoryName: r.business_categories?.name ?? null,
      verificationStatus: r.verification_status,
      city: loc.city ?? null, country: loc.country_code ?? null,
      latitude: loc.latitude ?? null, longitude: loc.longitude ?? null,
      distanceKm: distance === null ? null : Math.round(distance * 10) / 10,
      rating: Math.round(rating * 10) / 10, reviewCount: approvedReviews.length,
    }];
  });

  items.sort((a, b) => {
    if (hasNearMe && a.distanceKm !== null && b.distanceKm !== null && a.distanceKm !== b.distanceKm) {
      return a.distanceKm - b.distanceKm;
    }
    const verified = Number(b.verificationStatus === "verified") - Number(a.verificationStatus === "verified");
    return verified || b.rating - a.rating || b.reviewCount - a.reviewCount || a.name.localeCompare(b.name);
  });

  const total = items.length;
  const offset = (input.page - 1) * input.pageSize;
  items = items.slice(offset, offset + input.pageSize);
  return { items, total, page: input.page, pageSize: input.pageSize, input };
}
