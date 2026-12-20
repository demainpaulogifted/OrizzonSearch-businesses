export type GuideTopic = { title: string; description: string; body: string[]; faq: { q: string; a: string }[] };

// Extra guide topics merged into /guides/[slug] at module load.
export const EXTRA_TOPICS: Record<string, GuideTopic> = {
  "google-business-profile-alternative": {
    title: "Google Business Profile alternative: get discovered with a business directory listing",
    description: "Looking for a Google Business Profile alternative? OrizzonSearch is an online business directory where customers find businesses near them by city, category and reviews - no Google account required.",
    body: [
      "A Google Business Profile puts your business on Google Maps and Search, and it is free. But it is not the only way customers find you. Many people search business directories directly, browse by category, or look for businesses near them without opening Google Maps at all.",
      "OrizzonSearch Business is a Google Business Profile alternative built for local discovery. You create one rich business profile with photos, opening hours, products, services, phone numbers and directions. Your profile is published to a personalised home feed, category pages, city pages and near-me search.",
      "Why add a directory listing on top of Google? Three reasons. First, diversification: if your Google profile is suspended or not showing, customers can still find you. Second, intent: directory visitors are actively comparing businesses, reading reviews and choosing who to contact. Third, coverage: every published profile is added to the sitemap and indexed by search engines worldwide.",
      "Setting up is simple: add your business name, category and location, upload a profile picture, a banner and storefront photos, add your opening hours and contact details, then publish. Your listing starts appearing in search results, city pages like Businesses in Lagos and Businesses in Port Harcourt, and near-me results for visitors close to you.",
      "The best strategy is not either-or. Keep your free Google Business Profile for Maps, and add an OrizzonSearch listing so you are discoverable in a second ecosystem. Two indexed profiles mean two chances to be found for the same search."
    ],
    faq: [
      { q: "What is the best Google Business Profile alternative?", a: "A business directory that publishes an indexed public profile with reviews, hours and directions. OrizzonSearch Business is an independent alternative: your listing appears in search, category pages, city pages and near-me results, separate from Google." },
      { q: "Is OrizzonSearch a Google product?", a: "No. OrizzonSearch Business is an independent business discovery platform and is not affiliated with Google. Google Business Profile and Google Merchant Center are separate Google services." },
      { q: "Can I use both Google Business Profile and OrizzonSearch?", a: "Yes, and it is recommended. Keep your Google profile for Maps and add an OrizzonSearch listing for directory search, city pages and near-me discovery. Two indexed profiles double your chances of being found." },
      { q: "Do I need a Google account to list my business?", a: "No. You create an OrizzonSearch account with your email, add your business details and publish. No Google account is required." }
    ],
  },
  "add-business-to-google-maps": {
    title: "How to add your business to Google Maps for free (and get found beyond Google)",
    description: "Step-by-step: add your business to Google Maps with a free Google Business Profile, verify it, and list it on OrizzonSearch so customers find you in directories and near-me search too.",
    body: [
      "To add your business to Google Maps you create a free Google Business Profile at google.com/business. Sign in with a Google account, enter your business name, category and address, choose whether you visit customers or serve them at your location, and add your phone number and website.",
      "Google then asks you to verify the business, usually by postcard, phone, email or video. Verification can take days. Until it completes, your business may not appear on Maps - and even after verification, changes can take time to show.",
      "While you wait, you can be discoverable elsewhere. Create an OrizzonSearch Business listing: add your name, category, location, opening hours, profile picture, banner and storefront photos. Published profiles appear in directory search, city pages and near-me results, and are submitted to search engines through the sitemap.",
      "Tips that help both platforms: use the exact same business name, address and phone number everywhere (consistency builds trust with search engines), add real photos, keep opening hours current, and ask happy customers for reviews.",
      "Once your Google profile is live, keep it updated. Then maintain your directory listing too. Customers who search business near me on OrizzonSearch see your profile with ratings, hours and one-tap directions - even if they never open Google Maps."
    ],
    faq: [
      { q: "How do I add my business to Google Maps?", a: "Create a free Google Business Profile at google.com/business, enter your business name, category and address, then complete verification (postcard, phone, email or video). After verification your business can appear on Maps and Search." },
      { q: "How long does it take to appear on Google Maps?", a: "Verification usually takes a few days to two weeks depending on the method. After verification, new profiles can take additional days to surface in Maps results." },
      { q: "Can customers find my business before Google verification?", a: "Yes - on other platforms. An OrizzonSearch listing is published after review and appears in directory search, city pages and near-me results independently of Google." }
    ],
  },
  "google-business-profile-not-showing": {
    title: "Google Business Profile not showing? Common causes and how to get found anyway",
    description: "Google Business Profile not showing in Maps or Search? Check verification, suspension, categories and proximity - and add a directory listing so customers can still find you.",
    body: [
      "If your Google Business Profile is not showing, the most common causes are: the profile is not verified yet, it was suspended for policy reasons, the address or service area is wrong, the category does not match the search, or the searcher is too far from your location. Google also filters duplicate listings.",
      "Start with the basics: open your profile dashboard and check the verification status. If verification is pending, complete it. If the profile is suspended, review the guidelines (real storefront, accurate name without keyword stuffing, valid address) and request reinstatement.",
      "Check your category and services. A profile categorised as a restaurant will not show for searches about plumbing. Make sure the primary category matches what customers search for, and add services and products.",
      "Proximity matters: Maps ranks nearby businesses first. If you search from far away you may not see your own listing. Search from near your address, or check the profile directly in Maps.",
      "While you fix Google, do not stay invisible. Publish an OrizzonSearch Business listing so customers searching the directory, browsing your city page or using business near me can still find your phone number, hours, photos and directions. A second indexed profile is also insurance against future suspensions."
    ],
    faq: [
      { q: "Why is my Google Business Profile not showing?", a: "Usually because verification is incomplete, the profile is suspended, the category does not match the query, the address is wrong, or the searcher is far from your location. Check verification status first, then category and address." },
      { q: "How long does Google Business Profile reinstatement take?", a: "Reinstatement reviews typically take several days to a few weeks. Keep your information accurate and avoid editing the profile repeatedly while the review is pending." },
      { q: "How can customers find my business while Google is fixed?", a: "Publish a listing on a business directory like OrizzonSearch. Your profile with reviews, hours and directions appears in directory search, city pages and near-me results independently of Google." }
    ],
  },
  "list-my-business-free": {
    title: "List my business online: business listing sites that actually bring customers",
    description: "Want to list your business online? Compare business listing sites, see what a strong listing needs, and publish an OrizzonSearch profile that appears in search, city pages and near-me results.",
    body: [
      "Search for list my business online and you will find dozens of business listing sites: general directories, local directories, industry directories and map platforms. The goal is not to be listed everywhere - it is to be listed where customers actually look, with a profile complete enough to win the click.",
      "A strong business listing has: the exact business name, the right category, a real address and service area, current opening hours, a phone number customers can tap, a website link, a profile picture, a cover banner, real storefront photos, and reviews. Missing fields cost you visibility and trust.",
      "OrizzonSearch Business is built around that checklist. The listing wizard asks for your profile picture, banner and three to five storefront photos, your hours, location and contact details. Published profiles get a public page with reviews, an entry in the sitemap for search engines, and placement in category pages, city pages and the personalised home feed.",
      "Listing fees vary by platform. Some directories charge monthly subscriptions; OrizzonSearch uses a one-time listing fee for your location, shown before you pay. Browsing and searching the directory is always free for customers.",
      "After publishing, keep the listing alive: respond to reviews, update hours for holidays, refresh photos, and add products or services. Active profiles collect more views, more reviews and better placement in near-me results."
    ],
    faq: [
      { q: "Where can I list my business online?", a: "Start with a free Google Business Profile for Maps, then add a business directory listing such as OrizzonSearch Business for directory search, city pages and near-me discovery. Industry-specific directories can add extra coverage." },
      { q: "Is it free to list a business on OrizzonSearch?", a: "Searching and browsing are free. Publishing a business listing uses a one-time listing fee for your country, displayed before checkout - no monthly subscription." },
      { q: "What do I need to create a business listing?", a: "Business name and category, location and address, opening hours, phone number, a profile picture, a banner image and three to five storefront photos or videos. Reviews and products can be added after publishing." },
      { q: "How long until my listing appears in Google?", a: "Published profiles enter the sitemap immediately. Search engines typically crawl new sitemap entries within days, though indexing time varies." }
    ],
  },
};

// Extra paragraphs + FAQs appended to the existing guides.
export const GUIDE_BOOSTS: Record<string, { body: string[]; faq: { q: string; a: string }[] }> = {
  "google-business-profile": {
    body: [
      "Beyond Maps: a Google Business Profile works best alongside a directory listing. OrizzonSearch publishes your profile to category pages, city pages like Businesses in Enugu and Port Harcourt, and a personalised feed - surfaces Google does not cover.",
      "If your Google profile is ever suspended or not showing, a second indexed profile keeps your phone number, hours and directions discoverable while you fix it."
    ],
    faq: [
      { q: "What is a Google Business Profile alternative?", a: "A business directory listing with an indexed public profile. OrizzonSearch Business is an independent alternative with reviews, hours, photos and near-me search." },
      { q: "Can I have both a Google profile and a directory listing?", a: "Yes. Consistent name, address and phone across both profiles improves trust and gives customers two ways to find you." }
    ],
  },
  "google-merchant-center": {
    body: [
      "If you sell products online, Merchant Center covers Shopping ads. For the local side - customers searching business near me, browsing a city directory or comparing services - a discovery profile with reviews and hours does the work Merchant Center cannot.",
      "OrizzonSearch profiles support products and services alongside reviews, opening hours and directions, so your catalogue and your local presence live on one indexed page."
    ],
    faq: [
      { q: "Do I need Google Merchant Center for local services?", a: "No. Merchant Center is for product listings in Google Shopping. Local services are better served by a Google Business Profile plus a directory listing with reviews and hours." }
    ],
  },
  "discover-my-business-online": {
    body: [
      "One more channel: business directories. Customers who search a directory are comparing options right now - a complete profile with photos, hours and reviews wins those clicks.",
      "Consistency helps search engines trust you: use the same business name, address and phone number on your website, your Google profile and your directory listings."
    ],
    faq: [
      { q: "How do customers find my business without Google?", a: "Through business directories, city pages, category pages, near-me search, social links and word of mouth. An indexed OrizzonSearch profile covers the directory and near-me channels." }
    ],
  },
  "business-near-me": {
    body: [
      "OrizzonSearch also indexes city and state pages, so the same inventory powers browsing without location sharing: open Businesses in your city, filter by category, and contact the business directly.",
      "Business owners: near-me ranking rewards complete, active profiles. Add real photos, keep hours current, collect reviews, and your profile competes for every nearby search."
    ],
    faq: [
      { q: "How do I rank higher in business near me results?", a: "Complete your profile: accurate location coordinates, current opening hours, real photos, products or services, and steady customer reviews. Verified businesses are prioritised." },
      { q: "Can I find businesses near me without sharing location?", a: "Yes. Browse city pages like Businesses in Lagos or Port Harcourt, or search with a city name instead of using device location." }
    ],
  },
};
