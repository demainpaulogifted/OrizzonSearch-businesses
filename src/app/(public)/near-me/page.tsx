import type { Metadata } from "next";
import { faqJsonLd, siteUrl } from "@/lib/seo";
import { NearMeClient } from "./client";

export const metadata: Metadata = {
  title: "Businesses Near Me - Find Local Businesses Nearby",
  description: "Find businesses near me right now: OrizzonSearch uses your device location to show the closest verified local businesses, with ratings, reviews, opening hours and directions. Browse by city if you prefer not to share location.",
  alternates: { canonical: siteUrl("/near-me") },
};

const FAQ = [
  { q: "How do I find businesses near me?", a: "Allow location access on this page and OrizzonSearch ranks published businesses by distance from you, with ratings, reviews, opening hours and directions. You can also search by city name without sharing location." },
  { q: "Does OrizzonSearch track my location?", a: "No. Your browser asks permission each time, coordinates are used only to rank nearby results, and you can deny access and browse city pages instead." },
  { q: "Why are results different from Google Maps?", a: "OrizzonSearch is an independent business directory. Results come from published, approved listings on the platform, ranked by distance, verification and reviews." },
];

export default function NearMe() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqJsonLd(FAQ)) }} />
      <NearMeClient />
    </>
  );
}
