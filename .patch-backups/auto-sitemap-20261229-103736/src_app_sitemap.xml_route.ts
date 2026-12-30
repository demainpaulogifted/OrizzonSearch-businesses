import {
  SITEMAP_GROUPS,
  buildSitemapGroups,
  chunkEntries,
  groupLastmod,
  renderSitemapIndex,
  sitemapFileName,
  xmlResponse,
} from "@/lib/sitemaps";

export const revalidate = 3600;

export async function GET() {
  const files: { name: string; lastmod: string | null }[] = [];
  try {
    const groups = await buildSitemapGroups();
    for (const group of SITEMAP_GROUPS) {
      const chunks = chunkEntries(groups[group]);
      chunks.forEach((chunk, i) => {
        files.push({ name: sitemapFileName(group, i, chunks.length), lastmod: groupLastmod(chunk) });
      });
    }
  } catch {
    // Keep the index reachable even if the data source is temporarily down.
    for (const group of SITEMAP_GROUPS) files.push({ name: `${group}.xml`, lastmod: null });
  }
  return xmlResponse(renderSitemapIndex(files));
}