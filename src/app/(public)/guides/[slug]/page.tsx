import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { faqJsonLd, siteUrl } from "@/lib/seo";
import { ButtonLink } from "@/components/ui";
import { EXTRA_TOPICS, GUIDE_BOOSTS } from "@/lib/guides-extra";
const TOPICS: Record<string, { title: string; description: string; body: string[]; faq: { q: string; a: string }[] }> = {
  "google-business-profile": {
    title: "Google Business Profile: how customers find you — and what to add next",
    description: "Google Business Profile puts you on Maps and Search. Learn how it works, its limits, and how OrizzonSearch Business adds a personalised local discovery feed with reviews, suggestions and location-aware ranking.",
    body: [
      "A Google Business Profile is the free listing that shows your hours, photos, reviews and contact buttons on Google Search and Maps. It is the first step to being discoverable online.",
      "But a profile alone is passive: customers must already search for you. OrizzonSearch Business actively pushes your profile into personalised home feeds, near-me results, city and state discovery pages and profile suggestions, using each visitor's device location and interests.",
      "List your business once on OrizzonSearch Business and it is indexed in the sitemap submitted to Google and Bing, appears in Discover Businesses in Lagos, Abuja, Enugu, California, Arizona, Canada, Mexico, United Kingdom pages, and keeps collecting public customer reviews.",
    ],
    faq: [
      { q: "Where can people discover my business besides Google Business Profile?", a: "On OrizzonSearch Business: a location-aware local discovery feed with search, near-me ranking, country/state/city pages, personalised suggestions and public reviews." },
      { q: "Does OrizzonSearch Business replace Google Business Profile?", a: "It complements it. Keep your Google profile for Maps, and add OrizzonSearch for active discovery feeds and reviews that bring new customers to your door." },
    ],
  },
  "google-merchant-center": {
    title: "Google Merchant Center vs a local discovery profile",
    description: "Google Merchant Center lists products for Shopping ads. For local services and stores, a discovery profile with reviews, hours and near-me ranking is what brings customers in. Compare both and list free on OrizzonSearch Business.",
    body: [
      "Google Merchant Center feeds product data into Google Shopping surfaces. It is built for e-commerce catalogues, not for helping neighbours find your store, clinic or restaurant today.",
      "OrizzonSearch Business focuses on local discovery: your profile shows photos, working hours, phone, directions and website, collects customer reviews, and is ranked by distance for visitors searching businesses near me.",
      "Products and services you submit also appear on your profile and in search results, so you get catalogue visibility plus local discovery in one place.",
    ],
    faq: [
      { q: "Is OrizzonSearch Business like Google Merchant Center?", a: "It covers the local-discovery side Merchant Center does not: near-me ranking, opening hours, reviews, directions and personalised local feeds, alongside your products and services." },
    ],
  },
  "discover-my-business-online": {
    title: "How can people discover my business online?",
    description: "Step-by-step: claim a profile, add photos, hours and products, collect reviews, and get indexed everywhere — so customers searching business near me, or browsing city feeds, find you first.",
    body: [
      "1. Create your free business profile on OrizzonSearch Business and verify it. Verification unlocks the verified badge and priority placement.",
      "2. Add real photos, working hours, phone, website and products. Complete profiles rank higher in search and near-me results.",
      "3. Ask happy customers for reviews. Public reviews lift your rating and your position in discovery feeds.",
      "4. Stay active: profile visits, calls, direction clicks and website clicks are measured, and trending businesses get extra visibility in the live feed.",
      "5. Your profile is added to the sitemap and location pages (Discover Businesses in Nigeria, USA, Enugu, Lagos, Arizona, California, Canada, Mexico, United Kingdom, Abakaliki, Abuja and more), so search engines index it worldwide.",
    ],
    faq: [
      { q: "Where can people discover my business for free?", a: "On OrizzonSearch Business: free listing, public reviews, location pages and sitemap indexing included." },
      { q: "How long until my business appears in search engines?", a: "Published profiles enter the sitemap immediately; Google and Bing typically crawl new sitemap entries within days." },
    ],
  },
  "business-near-me": {
    title: "Business near me: how local ranking works here",
    description: "Searching business near me? OrizzonSearch Business reads your device location with permission, ranks verified businesses by distance, and filters by country, state/province and city — with live reviews and opening hours.",
    body: [
      "Near-me search uses your device coordinates (only after you allow location) and computes distance to every published business location, then sorts by closeness within your chosen radius.",
      "You can refine by country, state/province and city, by category, by verified-only, and by open-now. Results show rating, review count, photos and a one-tap call / directions / website action.",
      "Because every business location is indexed, the same ranking powers city pages like Discover Businesses in Enugu and Discover Businesses in Phoenix, so discovery works even without sharing location.",
    ],
    faq: [
      { q: "Why does the site ask for my location?", a: "Only to rank businesses near you. You can deny it and browse by city, state or country instead." },
    ],
  },
};
Object.assign(TOPICS, EXTRA_TOPICS);
for (const [k, v] of Object.entries(GUIDE_BOOSTS)) {
  const t = TOPICS[k];
  if (t) { t.body.push(...v.body); t.faq.push(...v.faq); }
}
export function generateStaticParams() { return Object.keys(TOPICS).map((slug) => ({ slug })); }
export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const t = TOPICS[slug];
  if (!t) return { title: "Guide not found" };
  return { title: t.title, description: t.description, alternates: { canonical: siteUrl(`/guides/${slug}`) }, openGraph: { title: t.title, description: t.description, url: siteUrl(`/guides/${slug}`), type: "article" } };
}
export default async function Guide({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const t = TOPICS[slug];
  if (!t) notFound();
  return (
    <div className="mx-auto max-w-3xl px-4 py-10">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqJsonLd(t.faq)) }} />
      <nav className="text-xs text-navy-600"><Link href="/">Home</Link> / <Link href="/guides">Guides</Link></nav>
      <h1 className="mt-3 text-2xl font-extrabold leading-snug text-navy-900 md:text-3xl">{t.title}</h1>
      <div className="mt-4 space-y-4 text-sm leading-7 text-navy-700">{t.body.map((p, i) => (<p key={i}>{p}</p>))}</div>
      <div className="mt-6 flex flex-wrap gap-2">
        <ButtonLink href="/dashboard/businesses" size="sm">List your business free</ButtonLink>
        <ButtonLink href="/near-me" variant="outlinePrimary" size="sm">Businesses near me</ButtonLink>
        <ButtonLink href="/discover" variant="outline" size="sm">Discover by location</ButtonLink>
      </div>
      <section className="mt-10 space-y-4">
        <h2 className="text-lg font-extrabold text-navy-900">FAQ</h2>
        {t.faq.map((f) => (<div key={f.q}><h3 className="text-sm font-bold text-navy-900">{f.q}</h3><p className="mt-1 text-sm leading-6 text-navy-600">{f.a}</p></div>))}
      </section>
    </div>
  );
}