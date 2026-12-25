import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import { siteUrl } from "@/lib/seo";

export const metadata: Metadata = {
  title: "Terms of Service",
  description:
    "The terms that govern use of OrizzonSearch Business: accounts, business listings, one-time listing fees, reviews, acceptable use, disclaimers and liability.",
  alternates: { canonical: siteUrl("/terms") },
};

const EMAIL = "support@orizzonsearch.com";

function S({ t, children }: { t: string; children: ReactNode }) {
  return (
    <section className="mt-8">
      <h2 className="text-lg font-bold text-navy-900">{t}</h2>
      <div className="mt-2 space-y-3 text-sm leading-7 text-navy-600">{children}</div>
    </section>
  );
}

export default function TermsPage() {
  return (
    <article className="mx-auto max-w-3xl px-4 py-12">
      <h1 className="text-3xl font-extrabold text-navy-900">Terms of Service</h1>
      <p className="mt-2 text-xs uppercase tracking-wider text-navy-600">Effective date: December 25, 2026</p>
      <p className="mt-4 text-sm leading-7 text-navy-600">
        These terms govern your use of orizzonsearch.com, operated by OrizzonSearch Business
        (&quot;OrizzonSearch&quot;, &quot;we&quot;, &quot;us&quot;). By accessing the site, creating an account or
        submitting a listing, you agree to these terms. If you do not agree, do not use the service.
      </p>

      <S t="1. The service">
        <p>
          OrizzonSearch is an online business directory that helps customers discover businesses and helps business
          owners get found online. We are an independent platform and are not affiliated with Google. We do not
          provide the goods or services of the businesses listed on the site, and a listing or verification badge
          is not an endorsement or guarantee.
        </p>
      </S>

      <S t="2. Eligibility and accounts">
        <p>
          You must be at least 18 years old and able to form a binding contract. If you act for a business, you
          confirm you are authorised to do so. You are responsible for the accuracy of your account information,
          for keeping your credentials confidential, and for all activity under your account.
        </p>
      </S>

      <S t="3. Business listings">
        <p>
          You may only list a business you own or are authorised to represent. Listing information must be accurate,
          current and lawful, including the business name, address, contact details, hours and category. We may
          review, edit for formatting, approve, reject, suspend or remove any listing that is misleading, duplicate,
          unlawful, infringing or inconsistent with these terms, without obligation to publish any submission.
        </p>
      </S>

      <S t="4. Listing fees and refunds">
        <p>
          Certain features, such as publishing a business listing, carry a one-time fee as displayed at checkout
          before payment. Fees are processed by third-party payment providers. If your listing cannot be published
          due to an error on our part, contact us within 7 days of payment for a refund or re-publication. Except
          where required by applicable law, fees are otherwise non-refundable once the listing is published.
        </p>
      </S>

      <S t="5. Reviews and user content">
        <p>
          Reviews must reflect a genuine, first-hand experience and must not be fake, incentivised without
          disclosure, defamatory, hateful or unlawful. Businesses must not review themselves or arrange misleading
          reviews. We may moderate, refuse or remove content at our discretion. You retain ownership of content you
          submit and grant us a worldwide, non-exclusive, royalty-free licence to host, display, reproduce and
          distribute it as part of operating and promoting the directory.
        </p>
      </S>

      <S t="6. Acceptable use">
        <p>You agree not to:</p>
        <ul className="list-disc space-y-2 pl-5">
          <li>use the service for any unlawful, fraudulent or deceptive purpose;</li>
          <li>impersonate any person or business, or misrepresent your affiliation;</li>
          <li>scrape, harvest or bulk-download data without our written consent;</li>
          <li>upload malware, spam or harmful code, or attempt to breach security or access controls;</li>
          <li>infringe intellectual property, privacy or other rights of any party;</li>
          <li>interfere with the operation of the platform or other users.</li>
        </ul>
      </S>

      <S t="7. Intellectual property">
        <p>
          The platform, its design, software, branding and compiled directory are owned by OrizzonSearch or its
          licensors and are protected by applicable laws. Except for content you submit, no part of the service may
          be copied, resold or exploited without our prior written permission.
        </p>
      </S>

      <S t="8. Third-party services and links">
        <p>
          The site links to third-party services such as maps, payment providers and business websites. We do not
          control and are not responsible for third-party content, products, policies or practices. Your dealings
          with listed businesses or third parties are solely between you and them.
        </p>
      </S>

      <S t="9. Disclaimers">
        <p>
          The service is provided on an &quot;as is&quot; and &quot;as available&quot; basis. While we work to keep
          the directory accurate, we do not warrant that listings, reviews or other content are complete, current or
          error-free, or that the service will be uninterrupted. Verify important details directly with a business
          before relying on them or entering a transaction.
        </p>
      </S>

      <S t="10. Limitation of liability">
        <p>
          To the maximum extent permitted by law, OrizzonSearch is not liable for indirect, incidental, special,
          consequential or punitive damages, or for loss of profits, data or goodwill, arising from your use of the
          service or your dealings with listed businesses. Where liability cannot be excluded, our aggregate
          liability is limited to the fees you paid to us in the twelve months before the claim arose.
        </p>
      </S>

      <S t="11. Indemnity">
        <p>
          You agree to indemnify and hold OrizzonSearch harmless from claims, damages and expenses (including
          reasonable legal fees) arising from your content, your listings, your use of the service, or your breach
          of these terms or applicable law.
        </p>
      </S>

      <S t="12. Suspension and termination">
        <p>
          We may suspend or terminate accounts or listings that breach these terms or pose risk to the platform or
          its users. You may stop using the service at any time and request account deletion via our contact page.
          Sections that by their nature should survive termination will survive.
        </p>
      </S>

      <S t="13. Changes to these terms">
        <p>
          We may update these terms from time to time. The current version is always posted here with an updated
          effective date. Continued use of the service after changes take effect constitutes acceptance.
        </p>
      </S>

      <S t="14. Governing law">
        <p>
          These terms are governed by the laws of the Federal Republic of Nigeria, without regard to conflict-of-law
          rules. Nothing in these terms limits consumer rights that cannot be waived under applicable law.
        </p>
      </S>

      <S t="15. Contact">
        <p>
          Questions about these terms:{" "}
          <a href={`mailto:${EMAIL}`} className="font-semibold text-brand-600">{EMAIL}</a> or via our{" "}
          <Link href="/contact" className="font-semibold text-brand-600">contact page</Link>. See also our{" "}
          <Link href="/privacy" className="font-semibold text-brand-600">Privacy Policy</Link>.
        </p>
      </S>
    </article>
  );
}