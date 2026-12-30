import type { Metadata } from "next";
import { getSiteUrl } from "@/lib/env";

export function siteUrl(path = "/") {
  return `${getSiteUrl()}${path}`;
}

export function businessMetadata(b: {
  name: string;
  slug: string;
  tagline?: string | null;
  description?: string | null;
  metaDescription?: string | null;
  logoUrl?: string | null;
  coverImageUrl?: string | null;
  categoryName?: string | null;
  verified?: boolean;
  city?: string | null;
  keywords?: string[];
}): Metadata {
  const abs = (u: string) => (u.startsWith("http") ? u : siteUrl(u));
  const clean = (t: string) => t.replace(/\s+/g, " ").trim();
  const clip = (t: string, n = 158) => {
    const c = clean(t);
    if (c.length <= n) return c;
    const cut = c.slice(0, n);
    const at = cut.lastIndexOf(" ");
    return (at > 80 ? cut.slice(0, at) : cut).replace(/[,;:.\-\s]+$/, "") + "...";
  };
  const title = b.name + (b.categoryName ? " - " + b.categoryName : "") + (b.city ? " in " + b.city : "");
  const fallback = b.name + (b.categoryName ? " - " + b.categoryName : "") + (b.city ? " in " + b.city : "") + ". Reviews, hours, contact and directions.";
  const description = b.metaDescription ? clean(b.metaDescription) : clip(b.description || b.tagline || fallback);
  const kw = [b.name, b.categoryName, b.city, ...(b.keywords ?? [])].filter((x): x is string => !!x);
  const ogImages: { url: string; width?: number; height?: number }[] = [];
  if (b.coverImageUrl) ogImages.push({ url: abs(b.coverImageUrl), width: 1200, height: 630 });
  if (b.logoUrl) ogImages.push({ url: abs(b.logoUrl) });
  const socialTitle = b.name + " | OrizzonSearch Business";
  return {
    title,
    description,
    keywords: kw,
    alternates: { canonical: "/" + b.slug },
    openGraph: {
      type: "website",
      url: siteUrl("/" + b.slug),
      title: socialTitle,
      description,
      images: ogImages.length ? ogImages : undefined,
      siteName: "OrizzonSearch Business",
    },
    twitter: { card: "summary_large_image", title: socialTitle, description, images: ogImages.length ? [ogImages[0].url] : undefined },
  };
}

export function localBusinessJsonLd(b: {
  name: string;
  slug: string;
  description?: string | null;
  tagline?: string | null;
  phone?: string | null;
  website?: string | null;
  logoUrl?: string | null;
  coverImageUrl?: string | null;
  addressLine1?: string | null;
  city?: string | null;
  state?: string | null;
  postalCode?: string | null;
  country?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  hours?: { weekday: number; opensAt: string | null; closesAt: string | null; isClosed: boolean }[];
}) {
  const dayMap: Record<number, string> = {
    0: "Sunday", 1: "Monday", 2: "Tuesday", 3: "Wednesday",
    4: "Thursday", 5: "Friday", 6: "Saturday",
  };
  const spec = (b.hours ?? [])
    .filter((h) => !h.isClosed && h.opensAt && h.closesAt)
    .map((h) => ({
      "@type": "OpeningHoursSpecification",
      dayOfWeek: dayMap[h.weekday],
      opens: h.opensAt!.slice(0, 5),
      closes: h.closesAt!.slice(0, 5),
    }));

  return {
    "@context": "https://schema.org",
    "@type": "LocalBusiness",
    name: b.name,
    url: siteUrl(`/${b.slug}`),
    description: b.description ?? b.tagline ?? "",
    image: [b.coverImageUrl, b.logoUrl].filter(Boolean),
    telephone: b.phone,
    address: {
      "@type": "PostalAddress",
      streetAddress: b.addressLine1,
      addressLocality: b.city,
      addressRegion: b.state,
      postalCode: b.postalCode,
      addressCountry: b.country,
    },
    geo:
      b.latitude != null && b.longitude != null
        ? { "@type": "GeoCoordinates", latitude: b.latitude, longitude: b.longitude }
        : undefined,
    openingHoursSpecification: spec.length ? spec : undefined,
    parentOrganization: { "@type": "Organization", name: "OrizzonSearch Business" },
  };
}
export function placeMetadata(p: { slug: string; name: string; kind: string }) {
  const title = `Discover Businesses in ${p.name} | Business Directory`;
  const description = `Discover Businesses in ${p.name} — browse the ${p.name} business directory - verified local businesses, stores and services in ${p.name}. Compare ratings, read customer reviews, view photos, opening hours, phone numbers and directions. Find businesses near you in ${p.name} on OrizzonSearch Business.`;
  return {
    title,
    description,
    alternates: { canonical: siteUrl(`/discover/${p.slug}`) },
    openGraph: { title: `${title} | OrizzonSearch Business`, description, url: siteUrl(`/discover/${p.slug}`), type: "website" },
    twitter: { card: "summary", title, description },
  };
}
export function placeJsonLd(p: { slug: string; name: string }, items: { name: string; slug: string }[]) {
  return {
    "@context": "https://schema.org",
    "@type": "CollectionPage",
    name: `Discover Businesses in ${p.name}`,
    url: siteUrl(`/discover/${p.slug}`),
    mainEntity: { "@type": "ItemList", itemListElement: items.map((b, i) => ({ "@type": "ListItem", position: i + 1, url: siteUrl(`/${b.slug}`), name: b.name })) },
  };
}
export function faqJsonLd(items: { q: string; a: string }[]) {
  return { "@context": "https://schema.org", "@type": "FAQPage", mainEntity: items.map((i) => ({ "@type": "Question", name: i.q, acceptedAnswer: { "@type": "Answer", text: i.a } })) };
}
export function websiteJsonLd() {
  return { "@context": "https://schema.org", "@type": "WebSite", name: "OrizzonSearch Business", url: siteUrl("/"), potentialAction: { "@type": "SearchAction", target: `${siteUrl("/search")}?q={search_term_string}`, "query-input": "required name=search_term_string" } };
}

export function organizationJsonLd() {
  return {
    "@context": "https://schema.org",
    "@type": "Organization",
    name: "OrizzonSearch Business",
    url: siteUrl("/"),
    logo: siteUrl("/og-image.png"),
    description:
      "OrizzonSearch Business is an independent online business directory. Find businesses near you with photos, opening hours, reviews and one-tap contact.",
  };
}
