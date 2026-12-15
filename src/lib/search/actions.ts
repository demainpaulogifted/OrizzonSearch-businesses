"use server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { clampRadius } from "@/lib/geo";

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
  logoUrl: string | null; coverImageUrl: string | null; categoryName: string | null;
  verificationStatus: string; city: string | null; country: string | null;
  latitude: number | null; longitude: number | null; distanceKm: number | null;
  rating: number; reviewCount: number;
};
export type SearchOutput = { items: SearchResult[]; total: number; page: number; pageSize: number; input: SearchInput };

export async function searchBusinesses(raw: unknown): Promise<SearchOutput> {
  const parsed = searchSchema.safeParse(raw);
  const input: SearchInput = parsed.success ? parsed.data : { page: 1, pageSize: 12 };
  const hasNearMe = typeof input.nearMeLat === "number" && typeof input.nearMeLng === "number";
  const radius = hasNearMe ? clampRadius(input.radiusKm) : null;
  const offset = (input.page - 1) * input.pageSize;
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("search_businesses", {
    p_q: input.q || null, p_category: input.categoryId || null, p_country: input.country || null,
    p_location: input.location || null, p_lat: hasNearMe ? input.nearMeLat! : null,
    p_lng: hasNearMe ? input.nearMeLng! : null, p_radius: radius,
    p_verified: !!input.verifiedOnly, p_open: !!input.openNow,
    p_limit: input.pageSize, p_offset: offset,
  });
  if (error) {
    console.warn("[search] rpc failed:", error.message);
    return { items: [], total: 0, page: input.page, pageSize: input.pageSize, input };
  }
  const rows = (data ?? []) as any[];
  const items: SearchResult[] = rows.map((r) => ({
    id: r.id, name: r.name, slug: r.slug, tagline: r.tagline, logoUrl: r.logo_url,
    coverImageUrl: r.cover_image_url, categoryName: r.category_name, verificationStatus: r.verification_status,
    city: r.city, country: r.country, latitude: r.latitude, longitude: r.longitude,
    distanceKm: r.distance_km != null ? Math.round(r.distance_km * 10) / 10 : null,
    rating: Number(r.rating) || 0, reviewCount: r.review_count ?? 0,
  }));
  return { items, total: rows[0]?.total_count ?? items.length, page: input.page, pageSize: input.pageSize, input };
}