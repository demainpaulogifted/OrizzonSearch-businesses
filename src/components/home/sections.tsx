import { ArrowRight, Flame, LayoutGrid, MapPin, Search, Store, TrendingUp } from "lucide-react";
import Image from "next/image";
import Link from "next/link";
import { Badge, ButtonLink, Card, buttonClasses } from "@/components/ui";

const cn = (...classes: (string | boolean | undefined | null)[]) => classes.filter(Boolean).join(" ");

const SKYLINE_PHOTO = "/hero-skyline.jpg";
const HERO_LOCATIONS = ["Lagos", "Abuja", "Port Harcourt", "Kano", "Ibadan"];
const POPULAR_SEARCHES = ["Restaurants", "Medical Clinics", "Real Estate", "Fashion Stores", "Tech Services"];
const CATEGORY_TILES = [
  { slug: "restaurants", name: "Restaurants", short: "Food", icon: "food", color: "text-orange-600" },
  { slug: "medical-clinics", name: "Medical", short: "Health", icon: "health", color: "text-red-600" },
  { slug: "real-estate", name: "Real Estate", short: "Property", icon: "home", color: "text-blue-600" },
  { slug: "fashion-stores", name: "Fashion", short: "Style", icon: "shirt", color: "text-pink-600" },
  { slug: "tech-services", name: "Tech Services", short: "Tech", icon: "code", color: "text-purple-600" },
];
const TILE_ICONS: Record<string, any> = {
  food: () => <span className="text-lg">🍽️</span>,
  health: () => <span className="text-lg">⚕️</span>,
  home: () => <span className="text-lg">🏠</span>,
  shirt: () => <span className="text-lg">👕</span>,
  code: () => <span className="text-lg">💻</span>,
};

export function Hero() {
  return (
    <section className="relative overflow-hidden">
      <Image src={SKYLINE_PHOTO} alt="" fill priority sizes="100vw" className="object-cover" aria-hidden />
      <div className="absolute inset-0 bg-gradient-to-r from-navy-950/95 via-brand-700/80 to-brand-600/30" aria-hidden />
      <div className="relative mx-auto grid max-w-7xl gap-6 px-4 pb-14 pt-8 md:pb-24 md:pt-14 lg:grid-cols-[minmax(0,1fr)_320px] lg:px-6">
        <div>
          <h1 className="text-2xl font-extrabold leading-snug text-white md:text-4xl lg:text-5xl">
            OrizzonSearch <span className="text-accent-400">Business</span>
          </h1>
          <p className="mt-3 max-w-xl text-base md:text-lg text-white/90">
            Find the best businesses, services and brands near you — anytime, anywhere.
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

export function FeaturedBusinesses({ businesses }: { businesses: any[] }) {
  if (businesses.length === 0) return null;
  return (
    <section className="mt-8">
      <div className="mb-4 flex items-center justify-between">
        <h2 className="text-lg font-extrabold text-navy-900 md:text-xl">Featured Businesses</h2>
        <ButtonLink href="/search" variant="outlinePrimary" size="sm">View all</ButtonLink>
      </div>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {businesses.slice(0, 6).map((b) => (
          <Card key={b.slug} className="overflow-hidden transition-shadow hover:shadow-lg">
            <Link href={`/${b.slug}`} className="block">
              <div className="relative aspect-[4/3] bg-soft">
                {b.photo ? (
                  <Image src={b.photo} alt={b.name} fill className="object-cover" sizes="(max-width:768px) 100vw, 33vw" />
                ) : (
                  <div className="absolute inset-0 flex items-center justify-center text-4xl">🏢</div>
                )}
              </div>
              <div className="p-4">
                <div className="mb-2 flex items-start justify-between gap-2">
                  <h3 className="line-clamp-2 text-base font-bold text-navy-900">{b.name}</h3>
                  {b.verified && <Badge tone="brand" className="shrink-0"><span className="text-xs">✓</span></Badge>}
                </div>
                <p className="mb-1 text-sm font-medium text-navy-700">{b.category}</p>
              </div>
            </Link>
          </Card>
        ))}
      </div>
    </section>
  );
}

export function PopularCategories({ categories }: { categories: any[] }) {
  if (categories.length === 0) return null;
  return (
    <section className="mt-10">
      <div className="mb-4 flex items-center justify-between">
        <h2 className="text-lg font-extrabold text-navy-900 md:text-xl">Popular Categories</h2>
        <ButtonLink href="/categories" variant="outlinePrimary" size="sm">All categories</ButtonLink>
      </div>
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
        {categories.slice(0, 8).map((c) => (
          <Link key={c.slug} href={`/categories#${c.slug}`} className="group">
            <Card className="overflow-hidden transition-all hover:shadow-md hover:-translate-y-0.5">
              <div className="relative aspect-[4/3] bg-gradient-to-br from-navy-100 to-soft">
                {c.photo ? (
                  <Image src={c.photo} alt={c.name} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
                ) : (
                  <div className="absolute inset-0 flex items-center justify-center text-5xl opacity-40">📁</div>
                )}
              </div>
              <div className="p-3 text-center">
                <h3 className="text-sm font-bold text-navy-900">{c.name}</h3>
              </div>
            </Card>
          </Link>
        ))}
      </div>
    </section>
  );
}

export function MoreBusinesses({ businesses }: { businesses: any[] }) {
  if (businesses.length === 0) return null;
  return (
    <section className="mt-10">
      <h2 className="mb-4 text-lg font-extrabold text-navy-900 md:text-xl">More Businesses Near You</h2>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        {businesses.slice(6).map((b) => (
          <Card key={b.slug} className="flex overflow-hidden transition-shadow hover:shadow-lg">
            <Link href={`/${b.slug}`} className="flex flex-1 items-center gap-4 p-3">
              <div className="relative size-20 shrink-0 overflow-hidden rounded-lg bg-soft">
                {b.photo ? (
                  <Image src={b.photo} alt={b.name} fill className="object-cover" sizes="80px" />
                ) : (
                  <div className="absolute inset-0 flex items-center justify-center text-2xl">🏢</div>
                )}
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-start justify-between gap-2">
                  <h3 className="line-clamp-1 text-sm font-bold text-navy-900">{b.name}</h3>
                  {b.verified && <Badge tone="brand" className="shrink-0"><span className="text-xs">✓</span></Badge>}
                </div>
                <p className="line-clamp-1 text-xs text-navy-600">{b.category}</p>
              </div>
            </Link>
          </Card>
        ))}
      </div>
    </section>
  );
}

export function RightRail() {
  return (
    <div className="space-y-4">
      <Card className="bg-gradient-to-br from-brand-600 to-primary-600 p-5 text-white">
        <h3 className="mb-2 text-base font-extrabold">List Your Business</h3>
        <p className="mb-3 text-sm opacity-90">Reach thousands of local customers</p>
        <ButtonLink href="/dashboard/businesses" variant="outline" className="w-full bg-white text-brand-700 hover:bg-white/90 border-0" size="sm" className="w-full">
          Get Started Free <ArrowRight className="size-4" />
        </ButtonLink>
      </Card>
      <Card className="p-4">
        <h3 className="mb-2 text-sm font-extrabold text-navy-900">Quick Links</h3>
        <div className="space-y-1.5 text-sm">
          <Link href="/near-me" className="block text-navy-600 hover:text-brand-700">Businesses Near Me</Link>
          <Link href="/top-businesses" className="block text-navy-600 hover:text-brand-700">Top Rated</Link>
          <Link href="/discover" className="block text-navy-600 hover:text-brand-700">Discover</Link>
          <Link href="/events" className="block text-navy-600 hover:text-brand-700">Events</Link>
        </div>
      </Card>
    </div>
  );
}
