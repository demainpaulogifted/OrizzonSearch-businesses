import Image from "next/image";
import Link from "next/link";
import {
  ArrowRight, BarChart3, Briefcase, Car, ChevronRight, Flame, Globe, GraduationCap,
  HeartPulse, Home, Info, Laptop, LayoutGrid, MapPin, Plane, Plus, Search,
  ShoppingBag, Sprout, Star, Store, TrendingUp, Trophy, Utensils, Zap, type LucideIcon,
} from "lucide-react";
import { ButtonLink, Card, SectionHeader, Stars, buttonClasses } from "@/components/ui";
import { cn } from "@/lib/utils";
import {
  CATEGORY_TILES, FEATURED_BUSINESSES, HERO_LOCATIONS, MORE_BUSINESSES,
  POPULAR_CATEGORY_CARDS, POPULAR_SEARCHES, SKYLINE_PHOTO, type HomeBusiness,
} from "@/lib/demo-data";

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
      <Star className="hidden size-6 fill-accent-400 text-accent-400 md:block" aria-hidden />
      <Star className="size-5 fill-primary-600 text-primary-600 md:hidden" aria-hidden />
    </>
  );
}

export function Hero() {
  return (
    <section className="relative overflow-hidden">
      <Image src={SKYLINE_PHOTO} alt="" fill priority sizes="100vw" className="object-cover" aria-hidden />
      <div className="absolute inset-0 bg-gradient-to-r from-navy-950/95 via-brand-700/80 to-brand-600/30" aria-hidden />
      <div className="relative mx-auto grid max-w-7xl gap-6 px-4 pb-14 pt-8 md:pb-24 md:pt-14 lg:grid-cols-[minmax(0,1fr)_320px] lg:px-6">
        <div>
          <h1 className="text-2xl font-extrabold leading-snug text-white md:text-4xl lg:text-5xl">
            <span className="md:hidden">
              Find the best <span className="text-accent-400">businesses</span> near you
            </span>
            <span className="hidden md:inline">
              OrizzonSearch <span className="text-accent-400">Business</span>
            </span>
          </h1>
          <p className="mt-3 hidden max-w-xl text-lg text-white/90 md:block">
            Find the best businesses, services and brands near you â€” anytime, anywhere.
          </p>
          <form action="/search" method="get" role="search" aria-label="Business search" className="mt-5 flex max-w-2xl items-center gap-1 rounded-full bg-white p-1.5 shadow-xl md:mt-7">
            <Search className="ml-3 size-5 shrink-0 text-navy-600" aria-hidden />
            <input
              name="q"
              type="search"
              placeholder="Search businesses, services..."
              aria-label="Search businesses"
              className="h-11 min-w-0 flex-1 bg-transparent px-2 text-sm text-navy-900 placeholder:text-navy-600/50 focus:outline-none"
            />
            <div className="flex shrink-0 items-center gap-1 border-l border-line pl-2">
              <MapPin className="size-4 text-primary-600" aria-hidden />
              <select name="location" aria-label="Location" defaultValue="Lagos" className="h-11 w-20 bg-transparent text-sm font-medium text-navy-900 focus:outline-none sm:w-32">
                <option value="">Your Location</option>
                {HERO_LOCATIONS.map((c) => (
                  <option key={c} value={c}>{c}</option>
                ))}
              </select>
            </div>
            <button type="submit" aria-label="Search" className={buttonClasses("primary", "md", "size-11 shrink-0 rounded-full p-0 md:w-auto md:px-6")}>
              <Search className="size-5" />
              <span className="hidden md:inline">Search</span>
            </button>
          </form>
          <div className="no-scrollbar mt-4 flex items-center gap-2 overflow-x-auto">
            <span className="flex shrink-0 items-center gap-1 text-sm font-bold text-accent-400">
              <Flame className="size-4" aria-hidden /> Popular:
            </span>
            {POPULAR_SEARCHES.map((s) => (
              <Link key={s} href={`/search?q=${encodeURIComponent(s)}`} className="whitespace-nowrap rounded-full bg-navy-950/40 px-3 py-1.5 text-xs font-medium text-white hover:bg-navy-950/60">
                {s}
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

export function BusinessCard({ b }: { b: HomeBusiness }) {
  return (
    <Card className="group overflow-hidden transition-shadow hover:shadow-md">
      <Link href={`/biz/${b.slug}`} className="block">
        <div className="relative h-28 md:h-36">
          <Image src={b.photo} alt={b.name} fill sizes="(max-width:768px) 50vw, 25vw" className="object-cover" />
          {b.topRated && (
            <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2.5 py-1 text-[11px] font-bold text-white">
              Top Rated <Star className="size-3 fill-accent-400 text-accent-400" aria-hidden />
            </span>
          )}
          {b.sample && (
            <span className="absolute left-2 top-2 rounded bg-navy-950/50 px-1.5 py-0.5 text-[10px] font-medium text-white/90">Sample</span>
          )}
        </div>
        <div className="p-3">
          <h3 className="line-clamp-1 text-sm font-extrabold text-navy-900 group-hover:text-brand-700 md:text-base">{b.name}</h3>
          {typeof b.rating === "number" ? <Stars rating={b.rating} reviewsLabel={b.reviewsLabel} /> : null}
          {b.location && (
            <p className="mt-1 flex items-center gap-1 text-xs text-navy-600">
              <MapPin className="size-3.5 shrink-0 text-primary-600" aria-hidden /> {b.location}
            </p>
          )}
        </div>
      </Link>
      <div className="flex items-center justify-between gap-2 px-3 pb-3">
        <span className="hidden rounded-full bg-primary-50 px-2.5 py-1 text-[11px] font-semibold text-primary-700 md:inline">{b.category}</span>
        <Link href={`/biz/${b.slug}`} className={buttonClasses("outlinePrimary", "sm", "ml-auto h-8 px-3 text-xs")}>
          <span className="md:hidden">View Business</span>
          <span className="hidden md:inline">View Details</span>
          <ArrowRight className="size-3.5" />
        </Link>
      </div>
    </Card>
  );
}

export function FeaturedBusinesses({ businesses }: { businesses: HomeBusiness[] }) {
  return (
    <section aria-labelledby="featured-heading" className="mt-6 md:mt-8">
      <SectionHeader title="Featured Businesses" icon={<FeaturedIcon />} action={<SeeAll href="/top-businesses" />} />
      <div className="grid grid-cols-2 gap-3 md:gap-4 xl:grid-cols-4">
        {businesses.slice(0, 4).map((b) => (
          <BusinessCard key={b.slug} b={b} />
        ))}
      </div>
    </section>
  );
}

export function GrowStrip() {
  return (
    <section className="mt-6 flex items-center gap-3 rounded-2xl bg-primary-50 p-4 lg:hidden">
      <Sprout className="size-8 shrink-0 text-green-600" aria-hidden />
      <div className="min-w-0 flex-1">
        <p className="flex items-center gap-1 text-sm font-extrabold text-navy-900">
          Grow Your Business <Info className="size-3.5 text-navy-600" aria-hidden />
        </p>
        <p className="text-xs text-navy-600">Get discovered by more customers.</p>
      </div>
      <ButtonLink href="/dashboard/businesses" size="sm" className="shrink-0 rounded-full">
        Seed Your Business <ArrowRight className="size-4" />
      </ButtonLink>
    </section>
  );
}

export function PopularCategories() {
  return (
    <section className="mt-8">
      <SectionHeader
        title="Popular Categories"
        icon={<LayoutGrid className="size-5 text-primary-600 md:size-6" aria-hidden />}
        action={<SeeAll href="/categories" />}
      />
      <div className="grid grid-cols-4 gap-2 md:gap-4">
        {POPULAR_CATEGORY_CARDS.map((c) => (
          <Link key={c.slug} href={`/categories#${c.slug}`} className="group overflow-hidden rounded-xl border border-line bg-white transition-shadow hover:shadow-md">
            <div className="relative h-16 md:h-32">
              <Image src={c.photo} alt={c.name} fill sizes="(max-width:768px) 25vw, 20vw" className="object-cover" />
            </div>
            <p className="p-2 text-center text-[11px] font-bold text-navy-900 group-hover:text-brand-700 md:text-sm">{c.name}</p>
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
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 md:gap-4 xl:grid-cols-4">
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