import type { Metadata } from "next";
import Link from "next/link";
import { PLACES } from "@/lib/places";
import { publishedBusinesses, locOf, citySlug } from "@/lib/discover";
import { siteUrl } from "@/lib/seo";

export const revalidate = 1800;

export const metadata: Metadata = {
  title: "Discover Businesses Worldwide",
  description: "Discover businesses worldwide by country, state and city. The OrizzonSearch business directory lists verified local shops, services and professionals with reviews, hours and directions.",
  alternates: { canonical: siteUrl("/discover") },
};

export default async function DiscoverIndex() {
  const businesses = await publishedBusinesses();
  const countryCodes = new Set<string>();
  const actual = new Map<string, { slug: string; name: string; country: string }>();

  for (const b of businesses) {
    const l = locOf(b);
    if (!l) continue;
    const country = (l.country_code ?? "").toUpperCase();
    if (country) countryCodes.add(country);

    if (l.city) {
      const slug = citySlug(l.city);
      if (slug) actual.set(`${country}:${slug}`, { slug, name: l.city, country });
    }
    if (l.state_region) {
      const slug = citySlug(l.state_region);
      if (slug) actual.set(`${country}:${slug}`, { slug, name: l.state_region, country });
    }
  }

  const countries = PLACES.filter((p) =>
    p.kind === "country" && countryCodes.has(p.country.toUpperCase())
  );

  return (
    <main className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">
        Discover Businesses Worldwide
      </h1>
      <p className="mt-2 max-w-3xl text-sm text-navy-600">
        Explore businesses that have been published and approved on OrizzonSearch Business.
        Locations appear here when eligible business listings exist.
      </p>

      {countries.length > 0 && (
        <div className="mt-6 grid gap-4 md:grid-cols-2 xl:grid-cols-3">
          {countries.map((c) => {
            const locations = [...actual.values()].filter((x) => x.country === c.country);
            return (
              <section key={c.slug} className="rounded-xl border border-line bg-white p-4">
                <Link href={`/discover/${c.slug}`} className="text-sm font-extrabold text-navy-900 hover:text-brand-700">
                  Discover Businesses in {c.name}
                </Link>
                {locations.length > 0 && (
                  <div className="mt-3 flex flex-wrap gap-1.5">
                    {locations.map((p) => (
                      <Link key={`${p.country}:${p.slug}`} href={`/discover/${p.slug}`}
                        className="rounded-full bg-soft px-2 py-1 text-xs font-semibold text-navy-700 hover:bg-primary-50">
                        {p.name}
                      </Link>
                    ))}
                  </div>
                )}
              </section>
            );
          })}
        </div>
      )}

      {countries.length === 0 && (
        <p className="mt-6 rounded-xl border border-line p-6 text-sm text-navy-600">
          No published business locations are available yet.
        </p>
      )}
    </main>
  );
}