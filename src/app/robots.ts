import { siteUrl } from "@/lib/seo";
export default function robots() {
  return {
    rules: [{ userAgent: "*", allow: "/", disallow: ["/admin", "/dashboard", "/account", "/api/"] }],
    sitemap: siteUrl("/sitemap.xml"),
  };
}