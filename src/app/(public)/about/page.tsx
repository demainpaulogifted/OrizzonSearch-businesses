import type { Metadata } from "next";
import { siteUrl } from "@/lib/seo";
import { ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = {
  title: "About OrizzonSearch Business",
  description: "OrizzonSearch Business is an independent online business directory. Find trusted businesses near you with photos, opening hours, reviews and one-tap contact - or list your business and get discovered online.",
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
        OrizzonSearch Business is an independent online business directory that helps people find trusted local
        businesses - and helps great businesses get found. From restaurants and shops to salons, clinics, repair
        services and professional firms, every listing answers the questions customers actually ask: what do you
        offer, where are you, when are you open, and how do I reach you right now?
      </p>

      <h2 className="mt-8 text-lg font-extrabold text-navy-900">Why we built OrizzonSearch</h2>
      <p className="mt-3 text-sm leading-7 text-navy-700">
        Too many excellent businesses are invisible online. Customers search, compare and decide in minutes, and a
        business without a clear, complete profile loses that customer to whoever shows up first. We built
        OrizzonSearch so one well-kept profile is enough: publish once and your business appears in directory search,
        category pages, city pages and near-me results, with photos, opening hours, products and direct contact
        buttons. Published profiles are also submitted to search engines through our sitemap, so customers can find
        you on Google and Bing too.
      </p>

      <div className="mt-8 grid gap-4 md:grid-cols-2">
        <Card className="p-5">
          <h2 className="text-sm font-extrabold text-navy-900">For customers</h2>
          <ul className="mt-3 list-disc space-y-1.5 pl-5 text-sm text-navy-700">
            <li>Search near you with your device location, or browse by city, state, country or category.</li>
            <li>Compare ratings and read customer reviews before you choose.</li>
            <li>See photos, opening hours, products and services on every profile.</li>
            <li>Call, message on WhatsApp, get directions or open a website in one tap.</li>
            <li>Save favourites, follow businesses and keep up with their events and offers.</li>
          </ul>
        </Card>
        <Card className="p-5">
          <h2 className="text-sm font-extrabold text-navy-900">For business owners</h2>
          <ul className="mt-3 list-disc space-y-1.5 pl-5 text-sm text-navy-700">
            <li>Create one rich profile: photos, opening hours, products with local-currency prices, services and multiple locations.</li>
            <li>Already listed? Claim your business profile and control how it appears.</li>
            <li>Publish with a one-time listing fee. Optional plans and promotions add extra reach when you want it.</li>
            <li>Post events and offers, and see how customers find and interact with your profile.</li>
          </ul>
        </Card>
      </div>

      <h2 className="mt-8 text-lg font-extrabold text-navy-900">How listings stay trustworthy</h2>
      <p className="mt-3 text-sm leading-7 text-navy-700">
        New listings are reviewed before they go live, customer reviews are moderated, and verified badges highlight
        businesses whose details have been confirmed. Owners can update their profiles at any time, so the
        information you see stays current.
      </p>

      <h2 className="mt-8 text-lg font-extrabold text-navy-900">Where OrizzonSearch works</h2>
      <p className="mt-3 text-sm leading-7 text-navy-700">
        OrizzonSearch is built for worldwide discovery: browse by country and city, or list your business wherever you
        operate. The directory is growing, and if your business is not listed yet, adding it takes only a few minutes.
      </p>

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