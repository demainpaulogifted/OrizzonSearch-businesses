import type { MetadataRoute } from "next";
import { getSiteUrl } from "@/lib/env";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      { userAgent: "*", allow: ["/"], disallow: ["/dashboard/", "/admin/", "/account/", "/api/"] },
    ],
    sitemap: `${getSiteUrl()}/sitemap.xml`,
  };
}