import { createClient } from "@/lib/supabase/server";

export type PublishedBusiness = {
  id: string;
  name: string;
  slug: string;
  tagline: string | null;
  logo_url: string | null;
  cover_image_url: string | null;
  verification_status: string;
  updated_at?: string | null;
  created_at?: string | null;
  category: { name: string; slug: string } | null;
  primary_location: {
    city: string | null;
    state_region: string | null;
    country_code: string | null;
    address_line1: string | null;
  }[];
  reviews: { moderation_status: string; rating: number }[];
};

export async function publishedBusinesses(): Promise<PublishedBusiness[]> {
  const supabase = await createClient();
  const results: PublishedBusiness[] = [];
  const pageSize = 500;

  for (let from = 0; ; from += pageSize) {
    const { data, error } = await supabase
      .from("businesses")
      .select(`
        id, name, slug, tagline, logo_url, cover_image_url,
        verification_status, updated_at, created_at,
        category:business_categories(name, slug),
        primary_location:business_locations!inner(
          city, state_region, country_code, address_line1
        ),
        reviews(moderation_status, rating)
      `)
      .eq("publication_status", "published")
      .eq("moderation_status", "approved")
      .eq("primary_location.is_primary", true)
      .eq("primary_location.publication_status", "published")
      .eq("primary_location.moderation_status", "approved")
      .order("name")
      .range(from, from + pageSize - 1);

    if (error) {
      console.error("[discover] published businesses query failed:", error.message);
      throw new Error("Unable to load published businesses.");
    }

    const batch = (data ?? []) as unknown as PublishedBusiness[];
    results.push(...batch);
    if (batch.length < pageSize) break;
  }

  return results;
}

export function citySlug(city: string): string {
  return city.toLowerCase().normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

export function cityTitle(slug: string): string {
  return slug.split("-").filter(Boolean)
    .map((w) => w[0].toUpperCase() + w.slice(1)).join(" ");
}

export function ratingOf(b: PublishedBusiness): { avg: number; count: number } {
  const rs = (b.reviews ?? []).filter((r) => r.moderation_status === "approved");
  return {
    count: rs.length,
    avg: rs.length
      ? Math.round((rs.reduce((a, r) => a + r.rating, 0) / rs.length) * 10) / 10
      : 0,
  };
}

export function locOf(b: PublishedBusiness) {
  return b.primary_location?.[0] ?? null;
}

export function locationLabel(b: PublishedBusiness): string | null {
  const l = locOf(b);
  if (!l) return null;
  return [l.city, l.country_code].filter(Boolean).join(", ") || null;
}