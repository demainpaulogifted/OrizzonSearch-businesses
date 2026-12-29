import {
  SITEMAP_GROUPS,
  type SitemapGroup,
  buildSitemapGroups,
  chunkEntries,
  renderUrlset,
  xmlResponse,
} from "@/lib/sitemaps";

export const revalidate = 3600;

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ name: string }> }
) {
  const { name } = await params;
  const match = /^([a-z]+)(?:-(\d+))?\.xml$/.exec(name);
  if (!match || !(SITEMAP_GROUPS as readonly string[]).includes(match[1])) {
    return new Response("Not found", { status: 404 });
  }
  const group = match[1] as SitemapGroup;

  const groups = await buildSitemapGroups();
  const chunks = chunkEntries(groups[group]);
  const chunkNumber = match[2] ? Number(match[2]) : 1;
  if (chunkNumber < 1 || chunkNumber > chunks.length || (chunks.length > 1 && !match[2])) {
    return new Response("Not found", { status: 404 });
  }

  return xmlResponse(renderUrlset(chunks[chunkNumber - 1]));
}