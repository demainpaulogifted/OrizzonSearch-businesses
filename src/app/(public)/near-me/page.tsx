import type { Metadata } from "next";
import { siteUrl } from "@/lib/seo";
import { NearMeClient } from "./client";
export const metadata: Metadata = {
  title: "Businesses Near Me",
  description: "Find businesses near me right now: OrizzonSearch Business uses your device location to show the closest verified local businesses, with ratings, reviews, opening hours and directions.",
  alternates: { canonical: siteUrl("/near-me") },
};
export default function NearMe() { return <NearMeClient />; }