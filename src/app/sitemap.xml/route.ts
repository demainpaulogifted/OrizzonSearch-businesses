import { siteUrl } from "@/lib/seo";
import { publishedBusinesses, citySlug, locOf } from "@/lib/discover";

export const revalidate = 3600;

export async function GET() {
  const businesses = await publishedBusinesses();
  const cities = Array.from(new Set(businesses.map((b) => locOf(b)?.city).filter((c): c is string => !!c)));
  const paths = [
    "/", "/categories", "/top-businesses", "/locations", "/search",
    ...businesses.map((b) => `/biz/${b.slug}`),
    ...cities.map((c) => `/locations/${citySlug(c)}`),
  ];
  const now = new Date().toISOString();
  const xml =
    `<?xml version="1.0" encoding="UTF-8"?>\n` +
    `<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n` +
    paths.map((p) =>
      `  <url>\n    <loc>${siteUrl(p)}</loc>\n    <lastmod>${now}</lastmod>\n` +
      `    <changefreq>${p === "/" ? "daily" : p.startsWith("/biz/") ? "weekly" : "daily"}</changefreq>\n` +
      `    <priority>${p === "/" ? "1.0" : p.startsWith("/biz/") ? "0.9" : "0.7"}</priority>\n  </url>`
    ).join("\n") +
    `\n</urlset>`;
  return new Response(xml, { headers: { "Content-Type": "application/xml; charset=utf-8", "Cache-Control": "public, max-age=3600" } });
}