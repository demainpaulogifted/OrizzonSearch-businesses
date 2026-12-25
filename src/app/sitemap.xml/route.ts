import { siteUrl } from "@/lib/seo";
import { publishedBusinesses, locOf, citySlug } from "@/lib/discover";
import { PLACES } from "@/lib/places";

export const revalidate = 3600;

function xmlEscape(value: string): string {
  return value.replace(/&/g, "&amp;").replace(/</g, "&lt;")
    .replace(/>/g, "&gt;").replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

export async function GET() {
  const businesses = await publishedBusinesses();
  const urls = new Map<string, string | null>();

  const add = (path: string, lastmod: string | null = null) => {
    const absolute = siteUrl(path);
    if (!urls.has(absolute)) urls.set(absolute, lastmod);
    else if (lastmod && (!urls.get(absolute) || lastmod > urls.get(absolute)!)) {
      urls.set(absolute, lastmod);
    }
  };

  for (const path of [
    "/", "/categories", "/top-businesses", "/locations", "/search",
    "/events", "/discover", "/near-me", "/guides",
    "/guides/google-business-profile",
    "/guides/google-merchant-center",
    "/guides/discover-my-business-online",
    "/guides/business-near-me",
    "/about", "/privacy", "/terms", "/contact",
    "/guides/google-business-profile-alternative",
    "/guides/add-business-to-google-maps",
    "/guides/google-business-profile-not-showing",
    "/guides/list-my-business-free",
  ]) add(path);

  const validCountryCodes = new Set<string>();
  const categorySlugs = new Set<string>();
  const actualLocations = new Map<string, { name: string; kind: "city" | "state" }>();

  for (const business of businesses) {
    add(`/${business.slug}`, business.updated_at ?? null);
    if (business.category?.slug) categorySlugs.add(business.category.slug);
    const loc = locOf(business);
    if (!loc) continue;

    if (loc.country_code) validCountryCodes.add(loc.country_code.toUpperCase());

    if (loc.city) {
      const slug = citySlug(loc.city);
      if (slug) actualLocations.set(slug, { name: loc.city, kind: "city" });
    }
    if (loc.state_region) {
      const slug = citySlug(loc.state_region);
      if (slug && !actualLocations.has(slug)) {
        actualLocations.set(slug, { name: loc.state_region, kind: "state" });
      }
    }
  }

  for (const slug of categorySlugs) add(`/categories/${slug}`);

  for (const place of PLACES) {
    if (place.kind === "country" && validCountryCodes.has(place.country.toUpperCase())) {
      add(`/discover/${place.slug}`);
    }
  }

  // Do not emit ambiguous city/state slugs or locations without eligible listings.
  const slugCounts = new Map<string, number>();
  for (const business of businesses) {
    const loc = locOf(business);
    if (!loc) continue;
    for (const name of [loc.city, loc.state_region]) {
      if (!name) continue;
      const slug = citySlug(name);
      slugCounts.set(slug, (slugCounts.get(slug) ?? 0) + 1);
    }
  }

  for (const [slug, place] of actualLocations) {
    const matchingPlaces = PLACES.filter((p) =>
      p.kind !== "country" && p.slug === slug
    );
    const hasCountrySpecificSeed = matchingPlaces.some((p) =>
      businesses.some((b) => {
        const l = locOf(b);
        return l &&
          l.country_code?.toUpperCase() === p.country.toUpperCase() &&
          (citySlug(l.city ?? "") === slug || citySlug(l.state_region ?? "") === slug);
      })
    );
    if (slugCounts.get(slug) === 1 || hasCountrySpecificSeed) {
      add(`/discover/${slug}`);
      if (place.kind === "city") add(`/locations/${slug}`);
    }
  }

  const body = [...urls.entries()].map(([loc, lastmod]) =>
    `  <url><loc>${xmlEscape(loc)}</loc>${lastmod && !Number.isNaN(Date.parse(lastmod))
      ? `<lastmod>${new Date(lastmod).toISOString()}</lastmod>` : ""}</url>`
  ).join("\n");

  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n` +
    `<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${body}\n</urlset>`;

  return new Response(xml, {
    headers: {
      "Content-Type": "application/xml; charset=utf-8",
      "Cache-Control": "public, max-age=3600, s-maxage=3600",
    },
  });
}