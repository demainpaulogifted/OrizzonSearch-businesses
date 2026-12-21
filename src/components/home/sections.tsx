import Image from "next/image";
import Link from "next/link";
import {
  ArrowRight, BarChart3, Briefcase, Car, ChevronRight, Flame, Globe, GraduationCap,
  HeartPulse, Home, Info, Laptop, LayoutGrid, MapPin, Plane, Plus, Search,
  ShoppingBag, Sprout, Star, Store, TrendingUp, Trophy, Utensils, Zap, type LucideIcon,
} from "lucide-react";
import { ButtonLink, Card, SectionHeader, Stars, buttonClasses } from "@/components/ui";
import { cookies } from "next/headers";
import { cn } from "@/lib/utils";
import { createClient } from "@/lib/supabase/server";

import { BusinessCard as SharedCard } from "@/components/business/business-card";
import { cardPhoto } from "@/lib/business/card-photo";
import {
  CATEGORY_TILES, FEATURED_BUSINESSES, HERO_LOCATIONS, MORE_BUSINESSES,
  POPULAR_CATEGORY_CARDS, POPULAR_SEARCHES, SKYLINE_PHOTO, type HomeBusiness, type PopularCategoryCard,
} from "@/lib/demo-data";

function regionName(code?: string | null): string {
  if (!code) return "";
  try {
    return new Intl.DisplayNames(["en"], { type: "region" }).of(code) ?? code;
  } catch {
    return code;
  }
}
const TILE_ICONS: Record<string, LucideIcon> = {
  restaurants: Utensils, shopping: ShoppingBag, health: HeartPulse, realestate: Home,
  technology: Laptop, education: GraduationCap, automotive: Car, business: Briefcase,
  travel: Plane, building: Store,
};

function SeeAll({ href, label = "View All" }: { href: string; label?: string }) {
  return (
    <Link href={href} className="flex shrink-0 items-center gap-1 text-xs font-bold text-primary-700 md:text-sm">
      <span className="md:hidden">See All</span>
      <span className="hidden md:inline">{label}</span>
      <ArrowRight className="size-4" />
    </Link>
  );
}

function FeaturedIcon() {
  return (
    <>
      <Star className="size-5 fill-primary-600 text-primary-600 md:size-6" aria-hidden />
    </>
  );
}

export function Hero() {
  return (
    <section className="relative isolate overflow-hidden bg-navy-950">
      <Image src={SKYLINE_PHOTO} alt="" fill priority sizes="100vw" className="object-cover object-center" aria-hidden />
      <div className="absolute inset-0 bg-gradient-to-r from-navy-950/95 via-navy-950/75 to-brand-700/30" aria-hidden />
      <div className="relative mx-auto grid min-w-0 max-w-7xl gap-6 px-4 pb-14 pt-10 sm:pt-12 md:pb-20 md:pt-16 lg:grid-cols-[minmax(0,1fr)_300px] lg:px-6">
        <div className="min-w-0">
          <h1 className="hero-heading max-w-4xl text-[clamp(2rem,7.2vw,4rem)] font-extrabold leading-[1.06] tracking-tight text-white">
            <span className="block">Find the best</span>
            <span className="block"><span className="text-accent-400">businesses</span> near you</span>
          </h1>

          <form
            action="/search"
            method="get"
            role="search"
            aria-label="Business search"
            className="mt-6 flex w-full min-w-0 max-w-5xl items-center gap-1 rounded-full border border-white/60 bg-white p-1.5 shadow-2xl sm:gap-2 sm:p-2"
          >
            <Search className="ml-2 size-5 shrink-0 text-navy-600 sm:ml-4 sm:size-6" aria-hidden />
            <input
              name="q"
              type="search"
              placeholder="Search businesses, services..."
              aria-label="Search businesses"
              className="h-11 min-w-0 flex-1 bg-transparent px-1 text-[12px] text-navy-900 placeholder:text-navy-600/55 focus:outline-none sm:h-12 sm:px-2 sm:text-base"
            />
            <div className="flex shrink-0 items-center gap-1 border-l border-line pl-2 sm:gap-2 sm:pl-3">
              <MapPin className="size-4 shrink-0 text-primary-600 sm:size-5" aria-hidden />
              <select
                name="location"
                aria-label="Location"
                defaultValue="Lagos"
                className="h-11 w-[68px] min-w-0 bg-transparent text-[12px] font-semibold text-navy-900 focus:outline-none sm:w-28 sm:text-sm"
              >
                <option value="">Your Location</option>
                {HERO_LOCATIONS.map((city) => (
                  <option key={city} value={city}>{city}</option>
                ))}
              </select>
            </div>
            <button
              type="submit"
              aria-label="Search"
              className={buttonClasses('primary', 'md', 'h-11 w-11 shrink-0 rounded-full p-0 sm:h-12 sm:w-auto sm:px-6')}
            >
              <Search className="size-5" aria-hidden />
              <span className="hidden sm:inline">Search</span>
            </button>
          </form>

          <div className="no-scrollbar mt-4 flex min-w-0 max-w-full items-center gap-2 overflow-x-auto pb-1">
            <span className="flex shrink-0 items-center gap-1 text-sm font-bold text-accent-400">
              <Flame className="size-4" aria-hidden /> Popular:
            </span>
            {POPULAR_SEARCHES.map((search) => (
              <Link
                key={search}
                href={`/search?q=${encodeURIComponent(search)}`}
                className="shrink-0 whitespace-nowrap rounded-full bg-navy-950/45 px-3 py-1.5 text-xs font-medium text-white transition-colors hover:bg-navy-950/70 sm:text-sm"
              >
                {search}
              </Link>
            ))}
          </div>
        </div>

        <div className="hidden lg:block">
          <Card className="p-5 shadow-xl">
            <div className="flex items-start gap-3">
              <span className="grid size-10 shrink-0 place-items-center rounded-lg bg-primary-50">
                <TrendingUp className="size-5 text-primary-600" aria-hidden />
              </span>
              <p className="text-lg font-extrabold leading-snug text-navy-900">Get Your Business Discovered!</p>
            </div>
            <p className="mt-2 text-sm text-navy-600">List your business on OrizzonSearch and reach more customers.</p>
            <ButtonLink href="/dashboard/businesses" className="mt-4 w-full">
              Add Your Business <ArrowRight className="size-4" />
            </ButtonLink>
          </Card>
        </div>
      </div>
      <svg viewBox="0 0 1440 60" preserveAspectRatio="none" className="absolute bottom-0 left-0 h-8 w-full text-white md:h-12" aria-hidden>
        <path d="M0,32 C240,60 480,0 720,16 C960,32 1200,60 1440,24 L1440,60 L0,60 Z" fill="currentColor" />
      </svg>
    </section>
  );
}

export function CategoryShortcutRow() {
  const tiles = [...CATEGORY_TILES, { slug: "more", name: "More Categories", short: "More", icon: "more", color: "text-brand-600" }];
  return (
    <div className="mx-auto max-w-7xl px-4 pt-5 lg:px-6">
      <div className="grid grid-cols-5 gap-2 md:grid-cols-10 md:gap-3">
        {tiles.map((t, i) => {
          const Icon = t.icon === "more" ? LayoutGrid : TILE_ICONS[t.icon] ?? Store;
          return (
            <Link
              key={t.slug}
              href={t.slug === "more" ? "/categories" : `/categories#${t.slug}`}
              className={cn(
                "flex flex-col items-center gap-2 rounded-xl bg-soft p-3 text-center transition-colors hover:bg-brand-50",
                i >= 4 && i <= 8 && "hidden md:flex"
              )}
            >
              <Icon className={cn("size-6", t.color)} aria-hidden />
              <span className="text-[11px] font-semibold leading-tight text-navy-900 md:text-xs">
                <span className="md:hidden">{t.short}</span>
                <span className="hidden md:block">{t.name}</span>
              </span>
            </Link>
          );
        })}
      </div>
    </div>
  );
}

export async function BusinessCard({ b }: { b: HomeBusiness }) {
  let location: string | null = b.location ?? null;
  let rating = typeof b.rating === "number" ? b.rating : 0.1;
  let label = b.reviewsLabel ?? "0";
  let verified = false;
  if (!b.sample) {
    const supabase = await createClient();
    const { data: row } = await supabase.from("businesses").select("id, verification_status").eq("slug", b.slug).maybeSingle();
    if (row) {
      verified = row.verification_status === "verified";
      const { data: locs } = await supabase.from("business_locations").select("city, country_code, is_primary").eq("business_id", row.id).order("is_primary", { ascending: false }).limit(1);
      const l = locs?.[0];
      if (l) location = [l.city, regionName(l.country_code)].filter(Boolean).join(", ") || location;
      const { data: revs } = await supabase.from("reviews").select("rating").eq("business_id", row.id).eq("moderation_status", "approved");
      const n = revs?.length ?? 0;
      if (n > 0) rating = Math.round((revs!.reduce((a: number, r: { rating: number }) => a + r.rating, 0) / n) * 10) / 10;
      label = n >= 1000 ? (n / 1000).toFixed(1).replace(/\.0$/, "") + "k" : String(n);
    }
  }
  return (
    <Card className="group flex h-[240px] flex-col overflow-hidden rounded-xl shadow-[0_1px_2px_rgba(11,31,58,0.06),0_10px_28px_-14px_rgba(11,31,58,0.22)] transition-all duration-200 hover:-translate-y-0.5 hover:shadow-[0_2px_4px_rgba(11,31,58,0.08),0_16px_36px_-16px_rgba(124,58,237,0.35)] md:h-[280px]">
      <Link href={`/biz/${b.slug}`} className="relative block min-h-0 flex-[2] overflow-hidden bg-soft">
        {b.photo ? (
          <Image src={b.photo} alt={b.name} fill sizes="(max-width:768px) 48vw, 25vw" className="object-cover object-[center_30%] transition-transform duration-300 group-hover:scale-[1.04]" />
        ) : (
          <div className="h-full bg-gradient-to-br from-primary-50 via-soft to-brand-50" />
        )}
        {(b.topRated || verified) && (
          <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2 py-0.5 text-[10px] font-bold text-white shadow-sm">
            Top Rated <Star className="size-3 fill-accent-400 text-accent-400" aria-hidden />
          </span>
        )}
        {b.sample && (
          <span className="absolute left-2 top-2 rounded bg-navy-950/50 px-1.5 py-0.5 text-[9px] font-medium text-white/90">Sample</span>
        )}
      </Link>
      <div className="flex min-h-0 flex-1 flex-col overflow-hidden px-2.5 pt-1.5 md:px-3 md:pt-1.5">
        <div className="space-y-0.5">
          <h3 className="line-clamp-1 text-[12px] font-extrabold leading-[1.25] text-navy-900 group-hover:text-brand-700 md:text-[14px]">{b.name}</h3>
          <Stars rating={rating} reviewsLabel={label} />
          <p className="flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
            <MapPin className="size-3.5 shrink-0 text-primary-600" aria-hidden /> {location || "Address on profile"}
          </p>
        </div>
        <div className="mt-auto flex justify-end pb-1 md:pb-1.5">
          <Link href={`/biz/${b.slug}`} className={buttonClasses("outlinePrimary", "sm", "h-6 gap-1 whitespace-nowrap px-2.5 text-[11px] md:h-7 md:px-3 md:text-xs")}>
            View Business
            <ArrowRight className="size-3.5" />
          </Link>
        </div>
      </div>
    </Card>
  );
}

export async function FeaturedBusinesses({ businesses }: { businesses: HomeBusiness[] }) {
  const cookieStore = await cookies();
  const interests = decodeURIComponent(cookieStore.get("oz_interests")?.value ?? "").split(",").filter(Boolean);
  const supabase = await createClient();
  const { data: pool } = await supabase.from("businesses").select("id,name,slug,cover_image_url,logo_url,verification_status,created_at,business_categories(slug,name),primary_location:business_locations!inner(city,country_code),reviews(rating,moderation_status)").eq("publication_status", "published").eq("moderation_status", "approved").limit(48);
  const map = (b: any) => {
    const revs = (b.reviews ?? []).filter((r: any) => r.moderation_status === "approved");
    const loc = (b.primary_location ?? [])[0];
    return { id: b.id, name: b.name, slug: b.slug, photo: cardPhoto(b.logo_url, b.cover_image_url, b.created_at) ?? "", rating: revs.length ? revs.reduce((a: number, r: any) => a + r.rating, 0) / revs.length : 0.1, reviews: revs.length, location: loc ? [loc.city, loc.country_code].filter(Boolean).join(", ") : null, verified: b.verification_status === "verified", topRated: b.verification_status === "verified", category: b.business_categories?.slug ?? null, created: b.created_at };
  };
  const all = (pool ?? []).map(map);
  const picked = interests.length ? all.filter((b) => b.category && interests.includes(b.category)).slice(0, 4) : [];
  const featuredSlugs = new Set(businesses.map((b) => b.slug));
  const fresh = [...all]
    .filter((b) => !featuredSlugs.has(b.slug))
    .sort((a, b) => String(b.created).localeCompare(String(a.created)))
    .slice(0, 4);
  const since = new Date(Date.now() - 864e5).toISOString();
  const { count: views24 } = await supabase.from("profile_views").select("*", { count: "exact", head: true }).gte("created_at", since);
  const { count: indexed } = await supabase.from("businesses").select("*", { count: "exact", head: true }).eq("publication_status", "published").eq("moderation_status", "approved");
  return (
    <section aria-labelledby="featured-heading" className="mt-6 md:mt-8">
      <SectionHeader title="Featured Businesses" icon={<FeaturedIcon />} action={<SeeAll href="/top-businesses" />} />
      <div className="no-scrollbar -mx-4 flex gap-2.5 overflow-x-auto px-4 pb-1 md:mx-0 md:gap-4 md:px-0">
        {businesses.slice(0, 6).map((b) => (
          <div key={b.slug} className="w-[48%] shrink-0 sm:w-[38%] md:w-[30%] lg:w-[23%]">
            <BusinessCard b={b} />
          </div>
        ))}
      </div>
      <div className="mt-3 flex flex-wrap items-center gap-x-4 gap-y-1 rounded-lg bg-soft px-3 py-2 text-[11px] font-semibold text-navy-600 md:text-xs">
        <span className="inline-flex items-center gap-1.5"><span className="size-1.5 animate-pulse rounded-full bg-green-500" aria-hidden /> Live discovery</span>
        <span>{(views24 ?? 0).toLocaleString()} profile views in 24h</span>
        <span>{(indexed ?? 0).toLocaleString()} businesses indexed</span>
        <Link href="/near-me" className="text-primary-700 hover:text-brand-700">Businesses near me â†’</Link>
      </div>
      {picked.length > 0 && (
        <div className="mt-6">
          <SectionHeader title="Picked for your interests" icon={<Star className="size-5 fill-primary-600 text-primary-600" aria-hidden />} action={<SeeAll href="/search" />} />
          <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:gap-4 xl:grid-cols-4">
            {picked.map((b) => (<BusinessCard key={b.id} b={{ ...b, location: b.location ?? undefined }} />))}
          </div>
        </div>
      )}
      {fresh.length > 0 && (
        <div className="mt-6">
          <SectionHeader title="New on OrizzonSearch" icon={<TrendingUp className="size-5 text-primary-600" aria-hidden />} action={<SeeAll href="/top-businesses" />} />
          <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:gap-4 xl:grid-cols-4">
            {fresh.map((b) => (<BusinessCard key={b.id} b={{ ...b, location: b.location ?? undefined }} />))}
          </div>
        </div>
      )}
    </section>
  );
}
export function GrowStrip() {
  return (
    <section className="mt-6 md:mt-8">
      <div className="flex flex-col gap-3 rounded-xl border border-line bg-gradient-to-r from-primary-50 via-white to-brand-50 p-4 md:flex-row md:items-center md:justify-between md:p-5">
        <div className="flex items-start gap-3">
          <span className="grid size-10 shrink-0 place-items-center rounded-lg bg-white shadow-sm"><Sprout className="size-5 text-green-600" aria-hidden /></span>
          <div>
            <p className="flex items-center gap-1.5 text-sm font-extrabold text-navy-900 md:text-base">Grow Your Business <Info className="size-3.5 text-navy-600" aria-hidden /></p>
            <p className="mt-0.5 text-xs text-navy-600 md:text-sm">Get discovered by more customers across Nigeria and beyond.</p>
          </div>
        </div>
        <ButtonLink href="/dashboard/businesses" size="sm" className="shrink-0 whitespace-nowrap">Add Your Business <ArrowRight className="size-4" /></ButtonLink>
      </div>
    </section>
  );
}

export function PopularCategories({ categories }: { categories?: PopularCategoryCard[] }) {
  const cards = categories && categories.length > 0 ? categories : POPULAR_CATEGORY_CARDS;
  return (
    <section className="mt-8">
      <SectionHeader
        title="Popular Categories"
        icon={<LayoutGrid className="size-5 text-primary-600 md:size-6" aria-hidden />}
      />
      <div className="no-scrollbar -mx-4 flex gap-2.5 overflow-x-auto px-4 pb-1 md:mx-0 md:gap-4 md:px-0">
        {cards.map((c) => (
          <Link
            key={c.slug}
            href={c.id ? `/search?categoryId=${c.id}` : `/search?q=${encodeURIComponent(c.name)}`}
            className="group w-[23%] shrink-0 overflow-hidden rounded-xl border border-line bg-white transition-shadow hover:shadow-md sm:w-[22%] md:w-[18%] lg:w-[14%]"
          >
            <div className="relative h-20 md:h-28 bg-soft">
              <Image src={c.photo} alt={c.name} fill sizes="(max-width:768px) 30vw, 15vw" className="object-cover transition-transform group-hover:scale-105" />
            </div>
            <p className="p-2 text-center text-[11px] font-bold leading-tight text-navy-900 group-hover:text-brand-700 md:text-sm">{c.name}</p>
          </Link>
        ))}
      </div>
    </section>
  );
}
export function MoreBusinesses({ businesses }: { businesses: HomeBusiness[] }) {
  return (
    <section className="mt-8">
      <SectionHeader
        title="More Businesses for You"
        icon={<TrendingUp className="size-5 text-primary-600 md:size-6" aria-hidden />}
        action={<SeeAll href="/search" />}
      />
      <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:gap-4 xl:grid-cols-4">
        {businesses.map((b) => (
          <BusinessCard key={b.slug} b={b} />
        ))}
      </div>
    </section>
  );
}

export function RightRail() {
  return (
    <div className="space-y-4">
      <Card className="relative overflow-hidden border-0 bg-gradient-to-br from-primary-600 via-primary-700 to-brand-700 p-5 text-white">
        <Globe className="size-7 text-white/90" aria-hidden />
        <p className="mt-2 text-xl font-extrabold leading-snug">Grow Your Business Online</p>
        <p className="mt-1 text-sm text-white/80">Be visible. Get customers. Grow faster.</p>
        <ButtonLink href="/dashboard/businesses" variant="outline" size="sm" className="mt-4 bg-white">
          Learn More <ArrowRight className="size-4" />
        </ButtonLink>
        <div className="pointer-events-none absolute bottom-4 right-4 flex items-end gap-1 opacity-40" aria-hidden>
          <span className="h-6 w-2.5 rounded-sm bg-white" />
          <span className="h-10 w-2.5 rounded-sm bg-white" />
          <span className="h-14 w-2.5 rounded-sm bg-white" />
          <span className="h-20 w-2.5 rounded-sm bg-accent-400" />
        </div>
      </Card>
      <Card className="p-4">
        <p className="mb-2 flex items-center gap-2 text-sm font-extrabold text-navy-900">
          <Zap className="size-4 text-primary-600" aria-hidden /> Quick Links
        </p>
        <ul className="space-y-1 text-sm">
          {[
            { href: "/categories", label: "Browse All Categories", icon: LayoutGrid },
            { href: "/top-businesses", label: "Top Rated Businesses", icon: Trophy },
            { href: "/dashboard/businesses", label: "Add Your Business", icon: Plus },
            { href: "/dashboard", label: "Business Dashboard", icon: BarChart3 },
          ].map((l) => (
            <li key={l.href}>
              <Link href={l.href} className="flex items-center gap-2 rounded-lg px-2 py-2 text-navy-700 hover:bg-soft hover:text-brand-700">
                <l.icon className="size-4 text-primary-600" aria-hidden />
                <span className="flex-1">{l.label}</span>
                <ChevronRight className="size-4 text-navy-600" aria-hidden />
              </Link>
            </li>
          ))}
        </ul>
      </Card>
    </div>
  );
}

export { FEATURED_BUSINESSES, MORE_BUSINESSES };
