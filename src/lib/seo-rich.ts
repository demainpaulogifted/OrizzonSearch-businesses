import { siteUrl } from "@/lib/seo";

type Hours = { weekday: number; opensAt: string | null; closesAt: string | null; isClosed: boolean };
type Review = { author: string; rating: number; title: string | null; body: string; date: string };

// Map directory category slugs to schema.org business subtypes so indexing
// platforms understand what the business is (the category line in Maps listings).
const CATEGORY_SCHEMA: Record<string, string> = {
  "restaurants-food": "Restaurant",
  "shopping-retail": "Store",
  "health-wellness": "MedicalBusiness",
  "real-estate": "RealEstateAgent",
  "technology-it": "ProfessionalService",
  "education-training": "EducationalOrganization",
  "automotive": "AutoRepair",
  "business-services": "ProfessionalService",
  "travel-tourism": "TravelAgency",
  "beauty-personal-care": "BeautySalon",
  "fashion-clothing": "ClothingStore",
  "home-furniture": "FurnitureStore",
  "electronics-gadgets": "ElectronicsStore",
  "media-publishing": "ProfessionalService",
  "arts-entertainment": "EntertainmentBusiness",
  "sports-fitness": "SportsActivityLocation",
  "agriculture-farming": "LocalBusiness",
  "construction-building": "GeneralContractor",
  "legal-services": "LegalService",
  "finance-insurance": "FinancialService",
  "logistics-delivery": "ProfessionalService",
  "hotels-lodging": "Hotel",
  "events-occasions": "ProfessionalService",
  "photography-videography": "ProfessionalService",
  "cleaning-services": "HomeAndConstructionBusiness",
  "religious-organizations": "PlaceOfWorship",
  "non-profit-ngo": "NGO",
  "government-public-services": "GovernmentOrganization",
  "pet-services": "LocalBusiness",
  "beauty-salons-spas": "BeautySalon",
  "bars-nightlife": "BarOrPub",
  "cafes-bakeries": "CafeOrCoffeeShop",
  "pharmacies": "Pharmacy",
  "hospitals-clinics": "MedicalClinic",
  "oil-gas-energy-services": "ProfessionalService",
};

export function richBusinessJsonLd(i: {
  name: string; slug: string; description: string | null; tagline: string | null;
  phone: string | null; website: string | null; logoUrl: string | null; coverImageUrl: string | null;
  addressLine1: string | null; city: string | null; state: string | null; postalCode: string | null; country: string | null;
  latitude: number | null; longitude: number | null; categoryName: string | null;
  keywords: string[]; sameAs: string[]; rating: number; reviewCount: number; reviews: Review[]; hours: Hours[];
  categorySlug?: string | null;
  galleryUrls?: string[];
  publicPhones?: string[];
  publicEmails?: string[];
  googleMapsUrl?: string | null;
}) {
  const profileUrl = siteUrl(`/${i.slug}`);
  const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  const dedupe = (arr: string[]) => [...new Set(arr)];
  const abs = (u: string) => (u.startsWith("http") ? u : siteUrl(u));
  // Profile picture first, then banner, then the storefront gallery.
  const images = dedupe([i.logoUrl, i.coverImageUrl, ...(i.galleryUrls ?? [])].filter((x): x is string => !!x)).map(abs);
  const phones = dedupe([i.phone, ...(i.publicPhones ?? [])].filter((x): x is string => !!x));
  const links = dedupe([profileUrl, i.website, ...i.sameAs].filter((x): x is string => !!x));
  const hoursSpec = i.hours.filter((h) => !h.isClosed && h.opensAt && h.closesAt).map((h) => ({
    "@type": "OpeningHoursSpecification", dayOfWeek: days[h.weekday], opens: h.opensAt!.slice(0, 5), closes: h.closesAt!.slice(0, 5),
  }));
  const addressText = [i.name, i.addressLine1, i.city, i.state, i.country].filter(Boolean).join(", ");
  const hasMap = i.googleMapsUrl
    || (i.latitude != null && i.longitude != null ? `https://www.google.com/maps/search/?api=1&query=${i.latitude},${i.longitude}` : null)
    || (addressText ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(addressText)}` : null);
  const subtype = i.categorySlug ? CATEGORY_SCHEMA[i.categorySlug] : undefined;
  const keywordList = [i.categoryName, ...i.keywords].filter((x): x is string => !!x);
  const node: Record<string, unknown> = {
    "@context": "https://schema.org",
    "@type": subtype || "LocalBusiness",
    "@id": `${profileUrl}#business`,
    name: i.name,
    url: profileUrl,
    description: i.description || i.tagline || undefined,
    slogan: i.tagline || undefined,
    image: images.length ? images : undefined,
    logo: i.logoUrl ? abs(i.logoUrl) : undefined,
    telephone: phones.length ? (phones.length === 1 ? phones[0] : phones) : undefined,
    keywords: keywordList.length ? keywordList.join(", ") : undefined,
    sameAs: links.length ? links : undefined,
    hasMap: hasMap || undefined,
    address: {
      "@type": "PostalAddress",
      streetAddress: i.addressLine1 || undefined,
      addressLocality: i.city || undefined,
      addressRegion: i.state || undefined,
      postalCode: i.postalCode || undefined,
      addressCountry: i.country || undefined,
    },
    geo: i.latitude != null && i.longitude != null ? { "@type": "GeoCoordinates", latitude: i.latitude, longitude: i.longitude } : undefined,
    openingHoursSpecification: hoursSpec.length ? hoursSpec : undefined,
  };
  const cps: Record<string, string>[] = [];
  for (const p of phones) cps.push({ "@type": "ContactPoint", contactType: "customer service", telephone: p });
  for (const e of i.publicEmails ?? []) cps.push({ "@type": "ContactPoint", contactType: "customer service", email: e });
  if (cps.length) node.contactPoint = cps;
  if (i.reviewCount > 0 && i.rating > 0) node.aggregateRating = { "@type": "AggregateRating", ratingValue: i.rating, reviewCount: i.reviewCount, bestRating: 5, worstRating: 1 };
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
