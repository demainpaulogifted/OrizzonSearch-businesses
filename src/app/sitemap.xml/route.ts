import { createClient } from "@/lib/supabase/server";
import { getSiteUrl } from "@/lib/env";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET() {
  const base = getSiteUrl();
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("slug, updated_at")
    .eq("publication_status", "published")
    .eq("moderation_status", "approved");

  const statics = ["/", "/categories", "/top-businesses", "/search", "/events"];
  const urls = [
    ...statics.map((p) => ({ loc: `${base}${p}`, lastmod: new Date().toISOString(), priority: p === "/" ? 1.0 : 0.7 })),
    ...(businesses ?? []).map((b) => ({
      loc: `${base}/biz/${b.slug}`,
      lastmod: b.updated_at,
      priority: 0.8,
    })),
  ];

  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls
  .map(
    (u) => `  <url>
    <loc>${escapeXml(u.loc)}</loc>
    <lastmod>${u.lastmod}</lastmod>
    <priority>${u.priority.toFixed(1)}</priority>
  </url>`
  )
  .join("\n")}
</urlset>`;

  return new Response(xml, {
    headers: { "Content-Type": "application/xml", "Cache-Control": "public, max-age=3600, s-maxage=3600" },
  });
}

function escapeXml(s: string) {
  return s.replace(/[<>&'"]/g, (c) => ({ "<": "&lt;", ">": "&gt;", "&": "&amp;", "'": "&apos;", '"': "&quot;" }[c]!));
}