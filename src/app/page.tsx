import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/env";
import { FEATURED_BUSINESSES, MORE_BUSINESSES, type HomeBusiness } from "@/lib/demo-data";
import {
  Hero, CategoryShortcutRow, FeaturedBusinesses, GrowStrip,
  PopularCategories, MoreBusinesses, RightRail,
} from "@/components/home/sections";

async function getBusinesses(): Promise<{ featured: HomeBusiness[]; more: HomeBusiness[]; live: boolean }> {
  if (!isSupabaseConfigured()) return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
  try {
    const supabase = await createClient();
    const { data } = await supabase
      .from("businesses")
      .select("slug,name,description,verification_status,logo_url,business_categories(name)")
      .eq("publication_status", "published")
      .eq("moderation_status", "approved")
      .limit(12);
    if (!data || data.length === 0) return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
    const rows: HomeBusiness[] = data.map((b) => {
      const cat = b.business_categories as { name?: string } | null;
      return {
        slug: b.slug,
        name: b.name,
        category: cat?.name ?? "Business",
        photo: b.logo_url ?? MORE_BUSINESSES[0].photo,
        verified: b.verification_status === "verified",
      };
    });
    return { featured: rows.slice(0, 4), more: rows, live: true };
  } catch {
    return { featured: FEATURED_BUSINESSES, more: MORE_BUSINESSES, live: false };
  }
}

export default async function HomePage() {
  const { featured, more, live } = await getBusinesses();
  return (
    <>
      <Hero />
      <CategoryShortcutRow />
      {!live && (
        <p className="mx-auto mt-4 max-w-7xl rounded-lg bg-accent-400/10 px-4 py-2 text-center text-xs text-navy-700 lg:px-6">
          Showing sample listings. Connect Supabase and publish businesses (Phase 2) to display live data.
        </p>
      )}
      <div className="mx-auto grid max-w-7xl gap-8 px-4 lg:grid-cols-[minmax(0,1fr)_300px] lg:px-6">
        <div className="min-w-0">
          <FeaturedBusinesses businesses={featured} />
          <GrowStrip />
          <PopularCategories />
          <MoreBusinesses businesses={more} />
        </div>
        <aside className="hidden pt-8 lg:block" aria-label="Promotions and quick links">
          <RightRail />
        </aside>
      </div>
    </>
  );
}