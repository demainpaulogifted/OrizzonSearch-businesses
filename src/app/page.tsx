import type { Metadata } from "next";
import Link from "next/link";
import { Sparkles, Trophy } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { BusinessCard } from "@/components/business/business-card";
import { Button, ButtonLink, Card, Input } from "@/components/ui";

export const metadata: Metadata = {
  title: "OrizzonSearch Business - Find & Discover Trusted Businesses",
  description: "Search verified business listings, read real reviews, and connect with the best businesses near you.",
};

function regionName(code?: string | null): string {
  if (!code) return "";
  try {
    return new Intl.DisplayNames(["en"], { type: "region" }).of(code) ?? code;
  } catch {
    return code;
  }
}
export default async function HomePage() {
  const supabase = await createClient();
  const { data: bizRows } = await supabase
    .from("businesses")
    .select("id,name,slug,tagline,logo_url,cover_image_url,verification_status,business_categories(name,slug)")
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .order("created_at", { ascending: false })
    .limit(24);
  const businesses = bizRows ?? [];
  const ids = businesses.map((b: any) => b.id);
  let locs: any[] = [];
  let revs: any[] = [];
  if (ids.length) {
    const l = await supabase.from("business_locations").select("business_id,city,country_code").in("business_id", ids).eq("is_primary", true);
    locs = l.data ?? [];
    const r = await supabase.from("reviews").select("business_id,rating").in("business_id", ids);
    revs = r.data ?? [];
  }
  const { data: catRows } = await supabase.from("business_categories").select("name,slug").eq("is_active", true).order("sort_order").limit(12);
  const categories = catRows ?? [];

  const locBy = new Map(locs.map((l: any) => [l.business_id, l]));
  const agg = new Map<string, { sum: number; n: number }>();
  for (const r of revs) {
    const v = Number(r.rating);
    if (!Number.isFinite(v) || v <= 0) continue;
    const a = agg.get(r.business_id) ?? { sum: 0, n: 0 };
    a.sum += v; a.n += 1;
    agg.set(r.business_id, a);
  }
  const cards = businesses.map((b: any) => {
    const a = agg.get(b.id);
    const rating = a && a.n ? a.sum / a.n : null;
    const reviews = a?.n ?? 0;
    const l = locBy.get(b.id);
    const location = [l?.city, regionName(l?.country_code)].filter(Boolean).join(", ");
    return {
      id: b.id as string,
      name: b.name as string,
      slug: b.slug as string,
      tagline: (b.tagline ?? null) as string | null,
      photo: (b.cover_image_url ?? b.logo_url ?? null) as string | null,
      rating, reviews, location,
      verified: b.verification_status === "verified",
      topRated: rating != null && rating >= 4.8 && reviews >= 1,
    };
  });
  const topRated = cards.filter((c) => c.topRated);

  return (
    <main className="mx-auto max-w-7xl px-4 pb-16 pt-6 md:px-6">
      <section className="rounded-2xl bg-gradient-to-br from-primary-600 to-brand-600 p-6 text-white md:p-10">
        <h1 className="text-2xl font-extrabold leading-tight md:text-4xl">Find &amp; discover trusted businesses near you</h1>
        <p className="mt-2 max-w-2xl text-sm text-white/85 md:text-base">
          Search verified listings, read real reviews, and connect with the best businesses across Nigeria and beyond.
        </p>
        <form action="/search" method="get" className="mt-5 flex max-w-xl gap-2">
          <Input name="q" placeholder="Search businesses, services, or places..." className="h-11 flex-1 border-0 bg-white text-navy-900" />
          <Button type="submit" variant="accent" className="h-11 shrink-0">Search</Button>
        </form>
        <div className="mt-4 flex flex-wrap gap-2">
          <ButtonLink href="/dashboard/businesses/new" variant="accent" size="sm">List your business</ButtonLink>
          <ButtonLink href="/discover" variant="outline" size="sm" className="border-white/40 bg-transparent text-white hover:bg-white/10">Explore discover</ButtonLink>
        </div>
      </section>

      {categories.length > 0 && (
        <section className="mt-6 flex flex-wrap gap-2">
          {categories.map((c: any) => (
            <Link key={c.slug} href={`/categories/${c.slug}`} className="rounded-full border border-line bg-white px-3 py-1.5 text-xs font-semibold text-navy-700 transition-colors hover:border-primary-600 hover:text-primary-700">
              {c.name}
            </Link>
          ))}
        </section>
      )}

      {topRated.length > 0 && (
        <section className="mt-8">
          <div className="mb-3 flex items-center gap-2">
            <Trophy className="size-5 text-accent-500" aria-hidden />
            <h2 className="text-lg font-extrabold text-navy-900 md:text-xl">Top Rated</h2>
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-3 md:gap-4 xl:grid-cols-4">
            {topRated.slice(0, 4).map((c) => (
              <BusinessCard key={c.id} name={c.name} slug={c.slug} photo={c.photo} rating={c.rating} reviews={c.reviews} location={c.location} topRated={c.topRated} verified={c.verified} tagline={c.tagline} />
            ))}
          </div>
        </section>
      )}

      <section className="mt-8">
        <div className="mb-3 flex items-center gap-2">
          <Sparkles className="size-5 text-primary-600" aria-hidden />
          <h2 className="text-lg font-extrabold text-navy-900 md:text-xl">Discover businesses</h2>
        </div>
        {cards.length > 0 ? (
          <div className="grid grid-cols-2 gap-3 md:grid-cols-3 md:gap-4 xl:grid-cols-4">
            {cards.map((c) => (
              <BusinessCard key={c.id} name={c.name} slug={c.slug} photo={c.photo} rating={c.rating} reviews={c.reviews} location={c.location} topRated={c.topRated} verified={c.verified} tagline={c.tagline} />
            ))}
          </div>
        ) : (
          <Card className="p-10 text-center">
            <p className="text-lg font-bold text-navy-900">No published businesses yet</p>
            <p className="mt-1 text-sm text-navy-600">Be the first to list your business and get discovered.</p>
            <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">List your business</ButtonLink>
          </Card>
        )}
      </section>
    </main>
  );
}
