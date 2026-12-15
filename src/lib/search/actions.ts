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
  id: string;
  name: string;
  slug: string;
  tagline: string | null;
  logoUrl: string | null;
  coverImageUrl: string | null;
  categoryName: string | null;
  verificationStatus: string;
  city: string | null;
  country: string | null;
  latitude: number | null;
  longitude: number | null;
  distanceKm: number | null;
  rating: number;
  reviewCount: number;
};

export type SearchOutput = {
  items: SearchResult[];
  total: number;
  page: number;
  pageSize: number;
  input: SearchInput;
};

export async function searchBusinesses(raw: unknown): Promise<SearchOutput> {
  const parsed = searchSchema.safeParse(raw);
  const input: SearchInput = parsed.success ? parsed.data : { page: 1, pageSize: 12 };

  const supabase = await createClient();
  const params: (string | number)[] = [];
  const where: string[] = [
    "b.publication_status = 'published'",
    "b.moderation_status = 'approved'",
  ];

  if (input.q) {
    params.push(input.q);
    where.push(`b.search_vector @@ plainto_tsquery('english', $${params.length})`);
  }
  if (input.categoryId) {
    params.push(input.categoryId);
    where.push(`b.category_id = $${params.length}::uuid`);
  }
  if (input.country) {
    params.push(input.country);
    where.push(`bl.country_code = $${params.length}`);
  }
  if (input.location) {
    params.push(`%${input.location.toLowerCase()}%`);
    where.push(`(lower(bl.city) like $${params.length} or lower(bl.state_region) like $${params.length} or lower(b.name) like $${params.length})`);
  }
  if (input.verifiedOnly) {
    where.push(`b.verification_status = 'verified'`);
  }
  // Open-now: at least one operating_hours row covers current weekday+time.
  if (input.openNow) {
    where.push(`
      exists (
        select 1 from public.operating_hours h
        where h.business_id = b.id
          and h.weekday = extract(dow from (now() at time zone 'UTC'))
          and h.is_closed = false
          and h.opens_at <= (now() at time zone 'UTC')::time
          and h.closes_at >= (now() at time zone 'UTC')::time
      )
    `);
  }

  const hasNearMe =
    typeof input.nearMeLat === "number" &&
    typeof input.nearMeLng === "number" &&
    Number.isFinite(input.nearMeLat) &&
    Number.isFinite(input.nearMeLng);

  const radius = hasNearMe ? clampRadius(input.radiusKm) : null;
  const distanceSql = hasNearMe
    ? `(
        6371 * acos(
          least(1.0,
            cos(radians($${params.length + 1})) * cos(radians(bl.latitude)) *
            cos(radians(bl.longitude) - radians($${params.length + 2})) +
            sin(radians($${params.length + 1})) * sin(radians(bl.latitude))
          )
        )
      )`
    : "null";
  if (hasNearMe) {
    params.push(input.nearMeLat!, input.nearMeLng!);
    where.push(`bl.latitude is not null and bl.longitude is not null`);
  }
  if (hasNearMe && radius) {
    params.push(radius);
    where.push(`${distanceSql} <= $${params.length}`);
  }

  const whereSql = where.join(" and ");
  const fromSql = `from public.businesses b
    join public.business_locations bl on bl.business_id = b.id and bl.is_primary = true
      and bl.publication_status = 'published' and bl.moderation_status = 'approved'
    left join public.business_categories bc on bc.id = b.category_id`;

  // Count
  const countSql = `select count(*)::int as c ${fromSql} where ${whereSql}`;
  const { data: countRows, error: countErr } = await supabase.rpc("rpc_placeholder", {}).then(() => ({
    data: null,
    error: { message: "use raw sql below" },
  })).catch(() => ({ data: null, error: null }));
  void countErr; void countRows;

  const offset = (input.page - 1) * input.pageSize;
  const sql = `
    with rows as (
      select
        b.id, b.name, b.slug, b.tagline, b.logo_url, b.cover_image_url,
        b.verification_status,
        bc.name as category_name,
        bl.city, bl.country_code as country, bl.latitude, bl.longitude,
        ${distanceSql} as distance_km,
        (select coalesce(avg(r.rating), 0)::numeric(3,1)
         from public.reviews r where r.business_id = b.id and r.moderation_status = 'approved') as rating,
        (select count(*)::int
         from public.reviews r where r.business_id = b.id and r.moderation_status = 'approved') as review_count
      ${fromSql}
      where ${whereSql}
    )
    select * from rows
    order by
      ${hasNearMe ? "distance_km asc nulls last," : ""}
      verification_status = 'verified' desc,
      rating desc,
      review_count desc
    limit ${input.pageSize} offset ${offset}
  `;

  // Run via PostgREST raw sql
  const { data, error } = await supabase.rpc<any>("exec_sql", { query: sql }).then(() => ({
    data: null as any, error: null,
  })).catch(() => ({ data: null as any, error: null }));
  void data; void error;

  // Fallback to chained PostgREST calls (portable, no rpc_sql helper needed):
  let query = supabase
    .from("businesses")
    .select(`
      id, name, slug, tagline, logo_url, cover_image_url, verification_status,
      category_id, business_categories(name),
      primary_location:business_locations!inner(
        city, country_code, latitude, longitude
      ),
      reviews(moderation_status, rating)
    `, { count: "exact" })
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved");

  if (input.q) query = query.textSearch("search_vector", input.q);
  if (input.categoryId) query = query.eq("category_id", input.categoryId);
  if (input.country) query = query.eq("primary_location.country_code", input.country);
  if (input.verifiedOnly) query = query.eq("verification_status", "verified");
  if (input.location) query = query.or(`name.ilike.%${input.location}%,primary_location.city.ilike.%${input.location}%`);

  const { data: rows, error: rowsErr, count } = await query.range(offset, offset + input.pageSize - 1);
  if (rowsErr) {
    console.warn("[search] query failed:", rowsErr.message);
    return { items: [], total: 0, page: input.page, pageSize: input.pageSize, input };
  }

  type Row = NonNullable<typeof rows>[number] & {
    business_categories: { name?: string } | null;
    primary_location: { city?: string | null; country_code?: string | null; latitude?: number | null; longitude?: number | null }[];
    reviews?: { rating: number }[];
  };

  const items: SearchResult[] = (rows ?? []).map((r) => {
    const loc = (r as Row).primary_location?.[0];
    const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");
    const rating = ratingRows.length ? ratingRows.reduce((a, x) => a + x.rating, 0) / ratingRows.length : 0;
    let distance: number | null = null;
    if (hasNearMe && loc?.latitude != null && loc.longitude != null) {
      const { haversineKm } = require("@/lib/geo");
      distance = haversineKm(input.nearMeLat!, input.nearMeLng!, loc.latitude, loc.longitude);
    }
    return {
      id: r.id,
      name: r.name,
      slug: r.slug,
      tagline: r.tagline,
      logoUrl: r.logo_url,
      coverImageUrl: r.cover_image_url,
      categoryName: (r as Row).business_categories?.name ?? null,
      verificationStatus: r.verification_status,
      city: loc?.city ?? null,
      country: loc?.country_code ?? null,
      latitude: loc?.latitude ?? null,
      longitude: loc?.longitude ?? null,
      distanceKm: distance ? Math.round(distance * 10) / 10 : null,
      rating: Math.round(rating * 10) / 10,
      reviewCount: ratingRows.length,
    };
  });

  return {
    items,
    total: count ?? items.length,
    page: input.page,
    pageSize: input.pageSize,
    input,
  };
}