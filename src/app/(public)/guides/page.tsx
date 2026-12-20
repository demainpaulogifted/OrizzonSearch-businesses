import type { Metadata } from "next";
import Link from "next/link";
import { siteUrl } from "@/lib/seo";
export const metadata: Metadata = { title: "Guides: get your Business — Discovered online", description: "Guides on Google Business Profile, Google Merchant Center, near-me search and how people can discover your business online with OrizzonSearch Business.", alternates: { canonical: siteUrl("/guides") } };
const LINKS = [
  ["google-business-profile", "Google Business Profile: how customers find you"],
  ["google-merchant-center", "Google Merchant Center vs local discovery"],
  ["discover-my-business-online", "How can people discover my business online?"],
  ["business-near-me", "Business near me: how local ranking works"],
  ["google-business-profile-alternative", "Google Business Profile alternative: directory listing"],
  ["add-business-to-google-maps", "How to add your business to Google Maps for free"],
  ["google-business-profile-not-showing", "Google Business Profile not showing? Fix it and get found"],
  ["list-my-business-free", "List my business online: business listing sites"],
];
export default function Guides() {
  return (
    <div className="mx-auto max-w-3xl px-4 py-10">
      <h1 className="text-2xl font-extrabold text-navy-900">Get your Business — Discovered online</h1>
      <ul className="mt-6 space-y-3">{LINKS.map(([s, t]) => (<li key={s}><Link href={`/guides/${s}`} className="text-sm font-bold text-primary-700 hover:text-brand-700">{t}</Link></li>))}</ul>
    </div>
  );
}