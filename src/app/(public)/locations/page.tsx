import type { Metadata } from "next";
import Link from "next/link";
import { MapPin } from "lucide-react";
import { publishedBusinesses, citySlug, locOf } from "@/lib/discover";
import { siteUrl } from "@/lib/seo";
import { SectionHeader } from "@/components/ui";

export const metadata: Metadata = {
  title: "Browse Businesses by City - Local Business Directory",
  description: "Local business directory by city: discover verified businesses city by city — addresses, phone numbers, opening hours and customer reviews.",
  alternates: { canonical: siteUrl("/locations") },
};

export default async function LocationsIndex() {
  const businesses = await publishedBusinesses();
  const counts = new Map<string, number>();
  for (const b of businesses) {
    const c = locOf(b)?.city; if (!c) continue;
    const s = citySlug(c); counts.set(s, (counts.get(s) ?? 0) + 1);
  }
  const cities = Array.from(counts.entries()).sort((a, b) => b[1] - a[1]);
  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Browse by City" subtitle="Every published, approved business — indexed for search" icon={<MapPin className="size-5 text-primary-600 md:size-6" />} />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4 xl:grid-cols-6">
        {cities.map(([slug, n]) => (
          <Link key={slug} href={`/locations/${slug}`} className="rounded-xl border border-line bg-white p-4 transition-shadow hover:shadow-md">
            <p className="text-sm font-extrabold text-navy-900">{slug.split("-").map((w) => w[0].toUpperCase() + w.slice(1)).join(" ")}</p>
            <p className="mt-1 text-xs text-navy-600">{n} business{n === 1 ? "" : "es"}</p>
          </Link>
        ))}
      </div>
      {cities.length === 0 && <p className="rounded-lg bg-soft p-6 text-sm text-navy-600">No published businesses yet.</p>}
    </div>
  );
}