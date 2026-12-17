import { siteUrl } from "@/lib/seo";

type Hours = { weekday: number; opensAt: string | null; closesAt: string | null; isClosed: boolean };
type Review = { author: string; rating: number; title: string | null; body: string; date: string };

export function richBusinessJsonLd(i: {
  name: string; slug: string; description: string | null; tagline: string | null;
  phone: string | null; website: string | null; logoUrl: string | null; coverImageUrl: string | null;
  addressLine1: string | null; city: string | null; state: string | null; postalCode: string | null; country: string | null;
  latitude: number | null; longitude: number | null; categoryName: string | null;
  keywords: string[]; sameAs: string[]; rating: number; reviewCount: number; reviews: Review[]; hours: Hours[];
}) {
  const url = siteUrl(`/biz/${i.slug}`);
  const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  const node: Record<string, unknown> = {
    "@context": "https://schema.org",
    "@type": "LocalBusiness",
    "@id": `${url}#business`,
    name: i.name,
    url,
    description: i.description || i.tagline || undefined,
    slogan: i.tagline || undefined,
    image: i.coverImageUrl || i.logoUrl || undefined,
    logo: i.logoUrl || undefined,
    telephone: i.phone || undefined,
    keywords: i.keywords.length ? i.keywords.join(", ") : undefined,
    sameAs: i.sameAs.length ? i.sameAs : undefined,
    address: {
      "@type": "PostalAddress",
      streetAddress: i.addressLine1 || undefined,
      addressLocality: i.city || undefined,
      addressRegion: i.state || undefined,
      postalCode: i.postalCode || undefined,
      addressCountry: i.country || undefined,
    },
    geo: i.latitude != null && i.longitude != null ? { "@type": "GeoCoordinates", latitude: i.latitude, longitude: i.longitude } : undefined,
    openingHoursSpecification: i.hours.filter((h) => !h.isClosed && h.opensAt && h.closesAt).map((h) => ({
      "@type": "OpeningHoursSpecification", dayOfWeek: days[h.weekday], opens: h.opensAt!.slice(0, 5), closes: h.closesAt!.slice(0, 5),
    })),
  };
  if (i.categoryName) node.additionalType = i.categoryName;
  if (i.reviewCount > 0) node.aggregateRating = { "@type": "AggregateRating", ratingValue: i.rating, reviewCount: i.reviewCount, bestRating: 5, worstRating: 1 };
  if (i.reviews.length) node.review = i.reviews.map((r) => ({
    "@type": "Review",
    author: { "@type": "Person", name: r.author },
    reviewRating: { "@type": "Rating", ratingValue: r.rating, bestRating: 5 },
    name: r.title || undefined,
    reviewBody: r.body,
    datePublished: r.date?.slice(0, 10),
  }));
  return node;
}

export function breadcrumbJsonLd(items: { name: string; path: string }[]) {
  return {
    "@context": "https://schema.org",
    "@type": "BreadcrumbList",
    itemListElement: items.map((it, idx) => ({ "@type": "ListItem", position: idx + 1, name: it.name, item: siteUrl(it.path) })),
  };
}

export function itemListJsonLd(name: string, paths: string[]) {
  return {
    "@context": "https://schema.org",
    "@type": "ItemList",
    name,
    numberOfItems: paths.length,
    itemListElement: paths.map((p, idx) => ({ "@type": "ListItem", position: idx + 1, url: siteUrl(p) })),
  };
}