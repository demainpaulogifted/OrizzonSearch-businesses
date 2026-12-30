import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/env";
import {
  FEATURED_BUSINESSES,
  MORE_BUSINESSES,
  POPULAR_CATEGORY_CARDS,
  photoForCategory,
  type HomeBusiness,
  type PopularCategoryCard,
} from "@/lib/demo-data";
import {
  Hero, CategoryShortcutRow,
  PopularCategories, RightRail,
} from "@/components/home/sections";
import { PersonalizedFeed } from "@/components/home/personalized-feed";
import { cardPhoto } from "@/lib/business/card-photo";
import { websiteJsonLd, organizationJsonLd } from "@/lib/seo";
import type { Metadata } from "next";

export const metadata: Metadata = { alternates: { canonical: "/" } };


async function getBusinesses(): Promise<{ featured: HomeBusiness[]; more: HomeBusiness[]; live: boolean }> {
  if (!isSupabaseConfigured()) return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
  try {
    const supabase = await createClient();
    const { data } = await supabase
      .from("businesses")
      .select("slug,name,description,verification_status,logo_url,cover_image_url,created_at,updated_at,business_categories(name),primary_location:business_locations(city,state_region,country_code,is_primary)")
      .eq("publication_status", "published")
      .eq("moderation_status", "approved")
      .limit(60);
    if (!data || data.length === 0) return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
    const rows: HomeBusiness[] = data.map((b) => {
      const cat = b.business_categories as { name?: string } | null;
      const locations = (b as any).primary_location as { city?: string; state_region?: string; country_code?: string; is_primary?: boolean }[] | null;
      const primaryLocation = Array.isArray(locations)
        ? locations.find((location) => location.is_primary) ?? locations[0]
        : null;
      return {
        slug: b.slug,
        name: b.name,
        category: cat?.name ?? "Business",
        location: [primaryLocation?.city, primaryLocation?.state_region, primaryLocation?.country_code].filter(Boolean).join(", "),
        photo: cardPhoto(b.logo_url, b.cover_image_url, (b as any).created_at) ?? MORE_BUSINESSES[0].photo,
        verified: b.verification_status === "verified",
        created_at: (b as any).updated_at,
      };
    });
    return { featured: rows.slice(0, 6), more: rows, live: true };
  } catch {
    return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
  }
}

async function getPopularCategories(): Promise<PopularCategoryCard[]> {
  if (!isSupabaseConfigured()) return POPULAR_CATEGORY_CARDS;
  try {
    const supabase = await createClient();
    const { data } = await supabase
      .from("business_categories")
      .select("id,name,slug,image_url,sort_order")
      .eq("is_active", true)
      .order("sort_order");
    if (!data || data.length === 0) return POPULAR_CATEGORY_CARDS;
    return data.map((c) => ({
      id: c.id as string,
      slug: c.slug as string,
      name: c.name as string,
      photo: photoForCategory(c.slug as string, c.image_url as string | null),
    }));
  } catch {
    return POPULAR_CATEGORY_CARDS;
  }
}

export default async function HomePage() {
  const [{ more, live }, categories] = await Promise.all([
    getBusinesses(),
    getPopularCategories(),
  ]);
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(websiteJsonLd()) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(organizationJsonLd()) }} />
      <Hero />
      <CategoryShortcutRow />
      {!live && (
        <p className="mx-auto mt-4 max-w-7xl rounded-lg bg-accent-400/10 px-4 py-2 text-center text-xs text-navy-700 lg:px-6">
          Showing sample listings. Connect Supabase and publish businesses (Phase 2) to display live data.
        </p>
      )}
      <div className="mx-auto grid max-w-7xl gap-8 px-4 lg:grid-cols-[minmax(0,1fr)_300px] lg:px-6">
        <div className="min-w-0">
          <PersonalizedFeed businesses={more}>
            <PopularCategories categories={categories} />
          </PersonalizedFeed>
        </div>
        <aside className="hidden pt-8 lg:block" aria-label="Promotions and quick links">
          <RightRail />
        </aside>
      </div>
    </>
  );
}
