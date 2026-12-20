import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { PLACES, findPlace, placesForCountry, type Place } from "@/lib/places";
import { citySlug, publishedBusinesses, locOf, ratingOf } from "@/lib/discover";
import { BusinessCard } from "@/components/business/business-card";
import { cardPhoto } from "@/lib/business/card-photo";
import { placeMetadata, placeJsonLd, faqJsonLd, websiteJsonLd } from "@/lib/seo";
import { ButtonLink, Card } from "@/components/ui";

export const revalidate = 1800;

export async function generateStaticParams() {
  return PLACES.map((p) => ({ slug: p.slug }));
}

async function resolvePlace(slug: string, businesses: Awaited<ReturnType<typeof publishedBusinesses>>): Promise<Place | undefined> {
  const seed = findPlace(slug);
  if (seed) {
    const exists = businesses.some((b) => {
      const l = locOf(b);
      if (!l) return false;
      if (seed.kind === "country") return l.country_code?.toUpperCase() === seed.country.toUpperCase();
      if (l.country_code?.toUpperCase() !== seed.country.toUpperCase()) return false;
      if (seed.kind === "city") return citySlug(l.city ?? "") === slug;
      return citySlug(l.state_region ?? "") === slug;
    });
    return exists ? seed : undefined;
  }

  const matches = new Map<string, Place>();
  for (const b of businesses) {
    const l = locOf(b);
    if (!l?.country_code) continue;
    if (l.city && citySlug(l.city) === slug) {
      const p: Place = { slug, name: l.city, kind: "city", country: l.country_code, admin1: l.state_region ?? undefined };
      matches.set(`city:${p.country}:${p.name}`, p);
    }
    if (l.state_region && citySlug(l.state_region) === slug) {
      const p: Place = { slug, name: l.state_region, kind: "state", country: l.country_code };
      matches.set(`state:${p.country}:${p.name}`, p);
    }
  }
  return matches.size === 1 ? [...matches.values()][0] : undefined;
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const businesses = await publishedBusinesses();
  const place = await resolvePlace(slug, businesses);
  if (!place) return { title: "Location not found", robots: { index: false, follow: true } };
  return placeMetadata(place);
}

export default async function DiscoverPlace({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const businesses = await publishedBusinesses();
  const p = await resolvePlace(slug, businesses);
  if (!p) notFound();

  const matching = businesses.filter((b) => {
    const l = locOf(b);
    if (!l) return false;
    if (p.kind === "country") return l.country_code?.toUpperCase() === p.country.toUpperCase();
    if (l.country_code?.toUpperCase() !== p.country.toUpperCase()) return false;
    if (p.kind === "state") return citySlug(l.state_region ?? "") === slug;
    return citySlug(l.city ?? "") === slug;
  });

  if (matching.length === 0) notFound();

  const rows = matching.slice(0, 24).map((b) => {
    const l = locOf(b);
    const rating = ratingOf(b);
    return {
      id: b.id,
      name: b.name,
      slug: b.slug,
      photo: cardPhoto(b.logo_url, b.cover_image_url, b.created_at),
      rating: rating.avg || 0.1,
      reviews: rating.count,
      location: l ? [l.city, l.country_code].filter(Boolean).join(", ") : null,
      verified: b.verification_status === "verified",
      topRated: b.verification_status === "verified",
    };
  });

  const related = p.kind === "country"
    ? placesForCountry(p.country).filter((x) => x.slug !== p.slug).filter((x) =>
        matching.some((b) => {
          const l = locOf(b);
          return x.kind === "city"
            ? citySlug(l?.city ?? "") === x.slug
            : citySlug(l?.state_region ?? "") === x.slug;
        })
      ).slice(0, 12)
    : [];

  const faq = [
    {
      q: `How can people discover my business online in ${p.name}?`,
      a: `You can create a business listing on OrizzonSearch Business. Published and approved listings can appear in relevant discovery and search pages. Visibility and search-engine indexing are not guaranteed.`,
    },
    {
      q: `Is OrizzonSearch Business Google Business Profile or Google Merchant Center?`,
      a: `No. OrizzonSearch Business is an independent Business — Discovery platform and is not affiliated with Google. Google Business Profile and Google Merchant Center are separate Google services.`,
    },
    {
      q: `Can I find businesses near me in ${p.name}?`,
      a: `Use the Near Me search option and choose to share your device location. Nearby results depend on available business location coordinates.`,
    },
  ];

  return (
    <main className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(placeJsonLd(p, rows)) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqJsonLd(faq)) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(websiteJsonLd()) }} />

      <nav className="text-xs text-navy-600">
        <Link href="/">Home</Link> / <Link href="/discover">Discover</Link> / <span className="text-navy-900">{p.name}</span>
      </nav>

      <h1 className="mt-3 text-2xl font-extrabold text-navy-900 md:text-3xl">
        Discover Businesses in {p.name}
      </h1>
      <p className="mt-2 max-w-3xl text-sm leading-6 text-navy-600">
        Explore published and approved businesses, shops and services in {p.name}.
        View available business profiles, contact details, photos and customer reviews.
      </p>

      <div className="mt-4 flex flex-wrap gap-2">
        <ButtonLink href="/near-me" size="sm">Businesses near me</ButtonLink>
        <ButtonLink href={`/search?location=${encodeURIComponent(p.name)}`} variant="outlinePrimary" size="sm">Search in {p.name}</ButtonLink>
        <ButtonLink href="/dashboard/businesses" variant="outline" size="sm">Add your business</ButtonLink>
      </div>

      {related.length > 0 && (
        <div className="mt-4 flex flex-wrap gap-1.5">
          {related.map((x) => (
            <Link key={x.slug} href={`/discover/${x.slug}`} className="rounded-full bg-soft px-2.5 py-1 text-xs font-semibold text-navy-700 hover:bg-primary-50">
              {x.name}
            </Link>
          ))}
        </div>
      )}

      <div className="mt-6 grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:gap-4 xl:grid-cols-4">
        {rows.map((r) => (
          <BusinessCard key={r.id} name={r.name} slug={r.slug} photo={r.photo}
            rating={r.rating} reviews={r.reviews} location={r.location}
            verified={r.verified} topRated={r.topRated} />
        ))}
      </div>

      <section className="mt-10 max-w-3xl space-y-4">
        <h2 className="text-lg font-extrabold text-navy-900">Frequently asked questions</h2>
        {faq.map((f) => (
          <div key={f.q}>
            <h3 className="text-sm font-bold text-navy-900">{f.q}</h3>
            <p className="mt-1 text-sm leading-6 text-navy-600">{f.a}</p>
          </div>
        ))}
      </section>
    </main>
  );
}