import type { Metadata } from "next";
import type { ReactNode } from "react";
import Link from "next/link";
import { siteUrl } from "@/lib/seo";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "How OrizzonSearch Business collects, uses, shares and protects personal data, including accounts, business listings, reviews, cookies and advertising.",
  alternates: { canonical: siteUrl("/privacy") },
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

export default function PrivacyPage() {
  return (
    <article className="mx-auto max-w-3xl px-4 py-12">
      <h1 className="text-3xl font-extrabold text-navy-900">Privacy Policy</h1>
      <p className="mt-2 text-xs uppercase tracking-wider text-navy-600">Effective date: December 25, 2026</p>
      <p className="mt-4 text-sm leading-7 text-navy-600">
        OrizzonSearch Business (&quot;OrizzonSearch&quot;, &quot;we&quot;, &quot;us&quot;) operates the online business
        directory at orizzonsearch.com. This policy explains what information we collect, how we use it, and the
        choices you have. By using the site, you agree to the practices described here.
      </p>

      <S t="1. Information we collect">
        <ul className="list-disc space-y-2 pl-5">
          <li><strong>Account information:</strong> name, email address and login credentials when you create an account. Passwords are stored in hashed form by our authentication provider.</li>
          <li><strong>Business listing information:</strong> business name, category, address, city, state, country, phone number, website, opening hours, description, logo and photos submitted by business owners or their representatives.</li>
          <li><strong>Reviews and ratings:</strong> the content, rating, display name and timestamp of reviews you publish.</li>
          <li><strong>Location data:</strong> if you use the near-me feature and grant browser permission, your approximate device location is used to show nearby results. We do not continuously track or store your precise location.</li>
          <li><strong>Payment information:</strong> listing fees are processed by third-party payment providers. We do not store full card numbers on our servers.</li>
          <li><strong>Usage data:</strong> pages visited, search queries, device and browser type, IP address, and cookie identifiers collected automatically for analytics, security and performance.</li>
        </ul>
      </S>

      <S t="2. How we use information">
        <p>
          We use information to operate and improve the directory; display business profiles, reviews and ratings
          publicly; authenticate accounts; process listing payments; respond to support requests; prevent fraud,
          spam and abuse; and comply with legal obligations. We do not sell personal information.
        </p>
      </S>

      <S t="3. Cookies and analytics">
        <p>
          We use cookies and similar technologies to keep you signed in, remember preferences, measure traffic and
          understand how the directory is used. You can control or delete cookies in your browser settings; some
          features may not work correctly without them.
        </p>
      </S>

      <S t="4. Advertising">
        <p>
          We may display advertising served by Google AdSense and other advertising partners. Third-party vendors,
          including Google, use cookies to serve ads based on prior visits to this and other websites. Google uses
          advertising cookies to enable it and its partners to serve ads based on your visits to this site and/or
          other sites on the Internet.
        </p>
        <p>
          You may opt out of personalised advertising by visiting{" "}
          <a href="https://adssettings.google.com" target="_blank" rel="noreferrer" className="font-semibold text-brand-600">Google Ads Settings</a>{" "}
          and{" "}
          <a href="https://www.aboutads.info/choices/" target="_blank" rel="noreferrer" className="font-semibold text-brand-600">aboutads.info</a>.
          For more information about how Google uses data, see{" "}
          <a href="https://policies.google.com/technologies/partner-sites" target="_blank" rel="noreferrer" className="font-semibold text-brand-600">Google&apos;s Privacy &amp; Terms</a>.
        </p>
      </S>

      <S t="5. How we share information">
        <p>We share data only with service providers that help us run the platform, under appropriate safeguards:</p>
        <ul className="list-disc space-y-2 pl-5">
          <li><strong>Supabase</strong> - database, authentication and file storage.</li>
          <li><strong>Vercel</strong> - website hosting and delivery.</li>
          <li><strong>Payment processors</strong> - to complete listing-fee transactions.</li>
          <li><strong>Google services</strong> - such as maps links, search indexing and advertising, where enabled.</li>
        </ul>
        <p>We may also disclose information where required by law, or to protect the rights, safety and integrity of the platform and its users.</p>
      </S>

      <S t="6. Public content and search engines">
        <p>
          Business profiles, reviews, ratings and photos are public by design. They are indexed by Google, Bing and
          other search engines and may remain visible in search results or caches after removal from the site. Do
          not include private information in public listings or reviews.
        </p>
      </S>

      <S t="7. Data retention">
        <p>
          We keep account and listing data while your account is active or as needed to provide the service, and
          retain limited records afterwards where required for legal, tax, security or dispute-resolution purposes.
        </p>
      </S>

      <S t="8. Security">
        <p>
          All traffic is encrypted in transit (HTTPS). We apply access controls and rely on reputable infrastructure
          providers. No method of transmission or storage is completely secure, so we cannot guarantee absolute
          security.
        </p>
      </S>

      <S t="9. Your rights and choices">
        <p>
          Subject to applicable law (including the Nigeria Data Protection Act and, where relevant, the GDPR), you
          may request access to, correction of, export of, or deletion of your personal data, and you may withdraw
          consent at any time. You can edit your account and listing details from your dashboard, or email{" "}
          <a href={`mailto:${EMAIL}`} className="font-semibold text-brand-600">{EMAIL}</a> to exercise any right,
          including account deletion. We respond within a reasonable period as required by law.
        </p>
      </S>

      <S t="10. Children">
        <p>
          The service is not directed to children under 13, and we do not knowingly collect their data. If you
          believe a child has provided personal information, contact us and we will delete it.
        </p>
      </S>

      <S t="11. International processing">
        <p>
          Our providers operate globally, so your data may be processed outside your country of residence. We take
          steps to ensure it remains protected in accordance with this policy and applicable law.
        </p>
      </S>

      <S t="12. Changes to this policy">
        <p>
          We may update this policy from time to time. The current version is always posted on this page with an
          updated effective date. Material changes will be highlighted on the site where appropriate.
        </p>
      </S>

      <S t="13. Contact us">
        <p>
          Questions or requests about privacy:{" "}
          <a href={`mailto:${EMAIL}`} className="font-semibold text-brand-600">{EMAIL}</a> or via our{" "}
          <Link href="/contact" className="font-semibold text-brand-600">contact page</Link>.
        </p>
      </S>
    </article>
  );
}