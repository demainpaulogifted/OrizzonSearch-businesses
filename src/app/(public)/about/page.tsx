import type { Metadata } from "next";
import { siteUrl } from "@/lib/seo";
import { ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = {
  title: "About OrizzonSearch Business",
  description: "OrizzonSearch Business is an independent online business directory. Find businesses near you, browse by city and category, read reviews, and list your business to get discovered online.",
  alternates: { canonical: siteUrl("/about") },
};

const orgLd = {
  "@context": "https://schema.org",
  "@type": "Organization",
  name: "OrizzonSearch Business",
  alternateName: "OrizzonSearch",
  url: siteUrl("/"),
  description: "Independent online business directory and local discovery platform.",
};

export default function AboutPage() {
  return (
    <main className="mx-auto max-w-3xl px-4 py-10">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(orgLd) }} />
      <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">About OrizzonSearch Business</h1>
      <p className="mt-3 text-sm leading-7 text-navy-700">
        OrizzonSearch is an online business directory built for local discovery. Customers find businesses near them,
        browse by city, state and country, compare ratings and reviews, and contact businesses directly with one tap.
      </p>
      <p className="mt-3 text-sm leading-7 text-navy-700">
        Business owners create one rich profile with photos, opening hours, products and services. Published profiles
        appear in directory search, category pages, city pages and near-me results, and are submitted to search engines
        through the sitemap so customers can find them on Google and Bing too.
      </p>
      <Card className="mt-6 p-5">
        <h2 className="text-sm font-extrabold text-navy-900">What you can do on OrizzonSearch</h2>
        <ul className="mt-3 list-disc space-y-1.5 pl-5 text-sm text-navy-700">
          <li>Find businesses near me using device location, with ratings, reviews and directions.</li>
          <li>Browse the business directory by city, state, country or category.</li>
          <li>Read customer reviews and compare top rated, verified businesses.</li>
          <li>List your business and get discovered online with a one-time listing fee.</li>
        </ul>
      </Card>
      <p className="mt-6 rounded-lg bg-soft p-4 text-xs leading-5 text-navy-600">
        OrizzonSearch Business is an independent business discovery platform and is not affiliated with Google.
        Google Business Profile and Google Merchant Center are separate Google services.
      </p>
      <div className="mt-6 flex flex-wrap gap-2">
        <ButtonLink href="/dashboard/businesses">Add Your Business</ButtonLink>
        <ButtonLink href="/guides" variant="outlinePrimary">Read the Guides</ButtonLink>
        <ButtonLink href="/locations" variant="outline">Browse by City</ButtonLink>
      </div>
    </main>
  );
}
