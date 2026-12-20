import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { MapPin } from "lucide-react";
import { publishedBusinesses, citySlug, cityTitle, locOf, locationLabel, ratingOf } from "@/lib/discover";
import { siteUrl } from "@/lib/seo";
import { itemListJsonLd, breadcrumbJsonLd } from "@/lib/seo-rich";
import { BusinessCard } from "@/components/business/business-card";
import { cardPhoto } from "@/lib/business/card-photo";
import { SectionHeader } from "@/components/ui";

export const revalidate = 600;

export async function generateMetadata({ params }: { params: Promise<{ city: string }> }): Promise<Metadata> {
  const { city } = await params;
  const title = cityTitle(city);
  return {
    title: `Best Businesses in ${title} — Addresses, Phone & Reviews`,
    description: `Discover verified businesses in ${title}: street addresses, phone numbers, websites, opening hours and real customer ratings on OrizzonSearch.`,
    alternates: { canonical: siteUrl(`/locations/${city}`) },
    openGraph: { title: `Best Businesses in ${title}`, description: `Verified local businesses in ${title} with reviews and contact details.`, url: siteUrl(`/locations/${city}`) },
  };
}

export default async function CityPage({ params }: { params: Promise<{ city: string }> }) {
  const { city } = await params;
  const all = await publishedBusinesses();
  const businesses = all.filter((b) => { const c = locOf(b)?.city; return !!c && citySlug(c) === city; });
  if (businesses.length === 0) notFound();
  const title = cityTitle(city);
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(itemListJsonLd(`Businesses in ${title}`, businesses.map((b) => `/${b.slug}`))) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(breadcrumbJsonLd([{ name: "Home", path: "/" }, { name: "Cities", path: "/locations" }, { name: title, path: `/locations/${city}` }])) }} />
      <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
        <SectionHeader title={`Businesses in ${title}`} subtitle={`${businesses.length} published & approved listing${businesses.length === 1 ? "" : "s"}`} icon={<MapPin className="size-5 text-primary-600 md:size-6" />} />
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
          {businesses.map((b) => {
            const r = ratingOf(b);
            return (
              <BusinessCard key={b.id} name={b.name} slug={b.slug} photo={cardPhoto(b.logo_url, b.cover_image_url, b.created_at)} rating={r.avg} reviews={r.count} location={locationLabel(b)} topRated={b.verification_status === "verified"} verified={b.verification_status === "verified"} tagline={b.tagline} />
            );
          })}
        </div>
      </div>
    </>
  );
}