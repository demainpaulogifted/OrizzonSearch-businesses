import { Country } from "country-state-city";
import { PLACES, findPlace, type Place } from "@/lib/places";
import { citySlug, locOf, type PublishedBusiness } from "@/lib/discover";

const seedCountryByCode = new Map<string, Place>(
  PLACES.filter((p) => p.kind === "country").map((p) => [p.country.toUpperCase(), p])
);

const countryCache = new Map<string, { name: string; slug: string }>();

function countryInfo(code: string): { name: string; slug: string } {
  const cc = code.toUpperCase();
  const cached = countryCache.get(cc);
  if (cached) return cached;
  const seed = seedCountryByCode.get(cc);
  const name = seed?.name ?? Country.getCountryByCode(cc)?.name ?? cc;
  const slug = seed?.slug ?? citySlug(name);
  const info = { name, slug };
  countryCache.set(cc, info);
  return info;
}

export function countrySlug(code: string): string {
  return countryInfo(code).slug;
}

/** True when a business belongs to a place (slug match OR display-name match). */
export function placeMatchesBusiness(p: Place, b: PublishedBusiness): boolean {
  const l = locOf(b);
  if (!l?.country_code) return false;
  if (l.country_code.toUpperCase() !== p.country.toUpperCase()) return false;
  if (p.kind === "country") return true;
  const field = p.kind === "city" ? l.city : l.state_region;
  if (!field) return false;
  const s = citySlug(field);
  return s === p.slug || s === citySlug(p.name);
}

/**
 * Single source of truth for /discover/{slug} AND the sitemap.
 * 1. Seeded PLACES win when they have listings.
 * 2. Otherwise auto-generate from live business data (any country, state, city).
 * 3. Ambiguous slugs (same name in several countries) are skipped, and a
 *    dynamic slug is suppressed when a seeded slug is canonical for it.
 */
export function resolvePlaceFrom(slug: string, businesses: PublishedBusiness[]): Place | undefined {
  const seed = findPlace(slug);
  if (seed) {
    return businesses.some((b) => placeMatchesBusiness(seed, b)) ? seed : undefined;
  }

  const matches = new Map<string, Place>();
  for (const b of businesses) {
    const l = locOf(b);
    if (!l?.country_code) continue;
    const cc = l.country_code.toUpperCase();
    const info = countryInfo(cc);
    if (info.slug === slug) {
      matches.set(`country:${cc}`, { slug, name: info.name, kind: "country", country: cc });
    }
    if (l.city && citySlug(l.city) === slug) {
      matches.set(`city:${cc}`, { slug, name: l.city, kind: "city", country: cc, admin1: l.state_region ?? undefined });
    }
    if (l.state_region && citySlug(l.state_region) === slug) {
      matches.set(`state:${cc}`, { slug, name: l.state_region, kind: "state", country: cc });
    }
  }

  const list = [...matches.values()];
  for (const kind of ["country", "city", "state"] as const) {
    const ofKind = list.filter((p) => p.kind === kind);
    if (ofKind.length !== 1) continue;
    const candidate = ofKind[0];
    const canonical = PLACES.find((s) =>
      s.kind === candidate.kind &&
      s.country.toUpperCase() === candidate.country.toUpperCase() &&
      s.slug !== candidate.slug &&
      citySlug(s.name) === citySlug(candidate.name)
    );
    if (canonical && businesses.some((b) => placeMatchesBusiness(canonical, b))) return undefined;
    return candidate;
  }
  return undefined;
}

/** Every slug that could resolve: seeds + everything derived from live listings. */
export function candidatePlaceSlugs(businesses: PublishedBusiness[]): Set<string> {
  const slugs = new Set<string>(PLACES.map((p) => p.slug));
  for (const b of businesses) {
    const l = locOf(b);
    if (!l) continue;
    if (l.country_code) slugs.add(countrySlug(l.country_code));
    if (l.city) { const s = citySlug(l.city); if (s) slugs.add(s); }
    if (l.state_region) { const s = citySlug(l.state_region); if (s) slugs.add(s); }
  }
  slugs.delete("");
  return slugs;
}