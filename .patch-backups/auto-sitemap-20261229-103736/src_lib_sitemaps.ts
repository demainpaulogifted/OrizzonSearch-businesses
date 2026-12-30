import { siteUrl } from "@/lib/seo";
import { publishedBusinesses, locOf, citySlug } from "@/lib/discover";
import { PLACES } from "@/lib/places";

export const SITEMAP_GROUPS = [
  "pages",
  "discovery",
  "map",
  "guides",
  "categories",
  "businesses",
  "countries",
  "states",
  "cities",
] as const;

export type SitemapGroup = (typeof SITEMAP_GROUPS)[number];

export type SitemapEntry = { path: string; lastmod: string | null };

const MAX_URLS_PER_SITEMAP = 45000;

const GUIDE_PATHS = [
  "/guides",
  "/guides/google-business-profile",
  "/guides/google-merchant-center",
  "/guides/discover-my-business-online",
  "/guides/business-near-me",
  "/guides/google-business-profile-alternative",
  "/guides/add-business-to-google-maps",
  "/guides/google-business-profile-not-showing",
  "/guides/list-my-business-free",
];

function isoDate(value: string | null | undefined): string | null {
  if (!value) return null;
  const time = Date.parse(value);
  return Number.isNaN(time) ? null : new Date(time).toISOString();
}

export async function buildSitemapGroups(): Promise<Record<SitemapGroup, SitemapEntry[]>> {
  const businesses = await publishedBusinesses();

  const groups: Record<SitemapGroup, SitemapEntry[]> = {
    pages: [],
    discovery: [],
    map: [],
    guides: [],
    categories: [],
    businesses: [],
    countries: [],
    states: [],
    cities: [],
  };

  const seen = new Map<string, SitemapEntry>();
  const add = (group: SitemapGroup, path: string, lastmod: string | null = null) => {
    const key = siteUrl(path);
    const mod = isoDate(lastmod);
    const existing = seen.get(key);
    if (existing) {
      if (mod && (!existing.lastmod || mod > existing.lastmod)) existing.lastmod = mod;
      return;
    }
    const entry: SitemapEntry = { path, lastmod: mod };
    seen.set(key, entry);
    groups[group].push(entry);
  };

  add("pages", "/");
  for (const path of ["/about", "/contact", "/privacy", "/terms", "/events"]) add("pages", path);
  for (const path of ["/discover", "/categories", "/locations", "/near-me", "/top-businesses"]) add("discovery", path);
  add("map", "/map");
  for (const path of GUIDE_PATHS) add("guides", path);

  const validCountryCodes = new Set<string>();
  const categorySlugs = new Set<string>();
  const actualLocations = new Map<string, { name: string; kind: "city" | "state" }>();
  const slugCounts = new Map<string, number>();

  for (const business of businesses) {
    add("businesses", `/${business.slug}`, business.updated_at ?? business.created_at ?? null);
    if (business.category?.slug) categorySlugs.add(business.category.slug);

    const loc = locOf(business);
    if (!loc) continue;
    if (loc.country_code) validCountryCodes.add(loc.country_code.toUpperCase());

    if (loc.city) {
      const slug = citySlug(loc.city);
      if (slug) {
        actualLocations.set(slug, { name: loc.city, kind: "city" });
        slugCounts.set(slug, (slugCounts.get(slug) ?? 0) + 1);
      }
    }
    if (loc.state_region) {
      const slug = citySlug(loc.state_region);
      if (slug) {
        if (!actualLocations.has(slug)) actualLocations.set(slug, { name: loc.state_region, kind: "state" });
        slugCounts.set(slug, (slugCounts.get(slug) ?? 0) + 1);
      }
    }
  }

  for (const slug of categorySlugs) add("categories", `/categories/${slug}`);

  for (const place of PLACES) {
    if (place.kind === "country" && validCountryCodes.has(place.country.toUpperCase())) {
      add("countries", `/discover/${place.slug}`);
    }
  }

  // Keep the existing guard: no ambiguous city/state slugs without a country-specific seed.
  for (const [slug, place] of actualLocations) {
    const matchingPlaces = PLACES.filter((p) => p.kind !== "country" && p.slug === slug);
    const hasCountrySpecificSeed = matchingPlaces.some((p) =>
      businesses.some((b) => {
        const l = locOf(b);
        return !!l &&
          l.country_code?.toUpperCase() === p.country.toUpperCase() &&
          (citySlug(l.city ?? "") === slug || citySlug(l.state_region ?? "") === slug);
      })
    );
    if ((slugCounts.get(slug) ?? 0) === 1 || hasCountrySpecificSeed) {
      if (place.kind === "city") {
        add("cities", `/discover/${slug}`);
        add("cities", `/locations/${slug}`);
      } else {
        add("states", `/discover/${slug}`);
      }
    }
  }

  return groups;
}

export function chunkEntries(entries: SitemapEntry[]): SitemapEntry[][] {
  if (entries.length <= MAX_URLS_PER_SITEMAP) return [entries];
  const chunks: SitemapEntry[][] = [];
  for (let i = 0; i < entries.length; i += MAX_URLS_PER_SITEMAP) {
    chunks.push(entries.slice(i, i + MAX_URLS_PER_SITEMAP));
  }
  return chunks;
}

export function sitemapFileName(group: SitemapGroup, chunkIndex: number, chunkCount: number): string {
  return chunkCount <= 1 ? `${group}.xml` : `${group}-${chunkIndex + 1}.xml`;
}

export function groupLastmod(entries: SitemapEntry[]): string | null {
  return entries.reduce<string | null>(
    (max, e) => (e.lastmod && (!max || e.lastmod > max) ? e.lastmod : max),
    null
  );
}

export function xmlEscape(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

export function renderUrlset(entries: SitemapEntry[]): string {
  const body = entries
    .map((e) => `  <url><loc>${xmlEscape(siteUrl(e.path))}</loc>${e.lastmod ? `<lastmod>${e.lastmod}</lastmod>` : ""}</url>`)
    .join("\n");
  return (
    `<?xml version="1.0" encoding="UTF-8"?>\n` +
    `<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${body}\n</urlset>`
  );
}

export function renderSitemapIndex(files: { name: string; lastmod: string | null }[]): string {
  const body = files
    .map((f) => `  <sitemap><loc>${xmlEscape(siteUrl(`/sitemaps/${f.name}`))}</loc>${f.lastmod ? `<lastmod>${f.lastmod}</lastmod>` : ""}</sitemap>`)
    .join("\n");
  return (
    `<?xml version="1.0" encoding="UTF-8"?>\n` +
    `<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${body}\n</sitemapindex>`
  );
}

export function xmlResponse(xml: string): Response {
  return new Response(xml, {
    headers: {
      "Content-Type": "application/xml; charset=utf-8",
      "Cache-Control": "public, max-age=3600, s-maxage=3600",
    },
  });
}