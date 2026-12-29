import { createClient } from "@/lib/supabase/server";
import { siteUrl } from "@/lib/seo";
import { publishedBusinesses, locOf, citySlug } from "@/lib/discover";
import { candidatePlaceSlugs, resolvePlaceFrom } from "@/lib/place-resolve";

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

  for (const business of businesses) {
    add("businesses", `/${business.slug}`, business.updated_at ?? business.created_at ?? null);
  }

  // Categories: every active category in the database, so new categories
  // appear in the sitemap automatically (empty ones render a real page).
  const categorySlugs = new Set<string>();
  const supabase = await createClient();
  const { data: cats, error: catError } = await supabase
    .from("business_categories")
    .select("slug")
    .eq("is_active", true)
    .order("sort_order");
  if (catError) {
    for (const b of businesses) if (b.category?.slug) categorySlugs.add(b.category.slug);
  } else {
    for (const c of (cats ?? []) as { slug: string | null }[]) if (c.slug) categorySlugs.add(c.slug);
  }
  for (const slug of categorySlugs) add("categories", `/categories/${slug}`);

  // Countries / states / cities: auto-generated with the SAME resolver the
  // /discover pages use, so every emitted URL resolves (no sitemap 404s).
  for (const slug of candidatePlaceSlugs(businesses)) {
    const place = resolvePlaceFrom(slug, businesses);
    if (!place) continue;
    if (place.kind === "country") add("countries", `/discover/${slug}`);
    else if (place.kind === "state") add("states", `/discover/${slug}`);
    else add("cities", `/discover/${slug}`);
  }

  // /locations/{city} resolves for ANY city that has published listings.
  for (const b of businesses) {
    const city = locOf(b)?.city;
    if (!city) continue;
    const s = citySlug(city);
    if (s) add("cities", `/locations/${s}`);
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