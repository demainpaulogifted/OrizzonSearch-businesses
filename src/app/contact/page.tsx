import type { Metadata } from "next";
import Link from "next/link";
import { Card, ButtonLink } from "@/components/ui";
import { siteUrl } from "@/lib/seo";

export const metadata: Metadata = {
  title: "Contact Us",
  description:
    "Contact the OrizzonSearch Business team for support, business listings and billing, corrections to listings, or privacy and legal requests.",
  alternates: { canonical: siteUrl("/contact") },
};

const EMAIL = "support@orizzonsearch.com";

const TOPICS = [
  { title: "General support", body: "Questions about using OrizzonSearch, your account, search, saved businesses or reviews.", subject: "General support" },
  { title: "Business listings & billing", body: "Add, edit or claim a listing, verification, listing fees, receipts and promotions.", subject: "Business listing" },
  { title: "Report incorrect information", body: "Wrong address, phone number or hours, a closed business, a duplicate or a suspicious review.", subject: "Correction request" },
  { title: "Privacy & legal", body: "Data access or deletion requests, copyright notices and other legal matters.", subject: "Privacy / legal" },
];

export default function ContactPage() {
  return (
    <div className="mx-auto max-w-4xl px-4 py-12">
      <h1 className="text-3xl font-extrabold text-navy-900">Contact Us</h1>
      <p className="mt-3 max-w-2xl text-sm leading-7 text-navy-600">
        We are a small team and we read every message. Pick the topic that matches your request and email us -
        we typically reply within 1-2 business days.
      </p>

      <div className="mt-8 grid gap-4 sm:grid-cols-2">
        {TOPICS.map((t) => (
          <Card key={t.title} className="p-6">
            <h2 className="text-base font-bold text-navy-900">{t.title}</h2>
            <p className="mt-2 text-sm leading-6 text-navy-600">{t.body}</p>
            <ButtonLink href={`mailto:${EMAIL}?subject=${encodeURIComponent(t.subject)}`} className="mt-4">
              Email us
            </ButtonLink>
          </Card>
        ))}
      </div>

      <p className="mt-6 text-sm text-navy-600">
        Direct email: <a href={`mailto:${EMAIL}`} className="font-semibold text-brand-600">{EMAIL}</a>
      </p>

      <section className="mt-10">
        <h2 className="text-lg font-bold text-navy-900">Before you write</h2>
        <ul className="mt-3 list-disc space-y-2 pl-5 text-sm leading-7 text-navy-600">
          <li>Want to get found online? <Link href="/dashboard/businesses" className="font-semibold text-brand-600">Add your business</Link> in a few minutes.</li>
          <li>Questions about getting on Google? Read our <Link href="/guides" className="font-semibold text-brand-600">free guides</Link>.</li>
          <li>Learn who we are on the <Link href="/about" className="font-semibold text-brand-600">About page</Link>.</li>
        </ul>
      </section>
    </div>
  );
}