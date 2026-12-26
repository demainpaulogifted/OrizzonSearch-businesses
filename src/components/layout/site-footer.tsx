import Link from "next/link";

const COLS: { title: string; links: { href: string; label: string }[] }[] = [
  {
    title: "Discover",
    links: [
      { href: "/categories", label: "Categories" },
      { href: "/top-businesses", label: "Top Businesses" },
      { href: "/search", label: "Search" },
      { href: "/events", label: "Events" },
    ],
  },
  {
    title: "For Business",
    links: [
      { href: "/dashboard/businesses", label: "Add Your Business" },
      { href: "/dashboard", label: "Business Workspace" },
      { href: "/dashboard/promotions", label: "Promotions" },
      { href: "/dashboard/analytics", label: "Analytics" },
    ],
  },
  {
    title: "Account",
    links: [
      { href: "/account", label: "My Account" },
      { href: "/saved", label: "Saved Businesses" },
      { href: "/reviews", label: "My Reviews" },
      { href: "/following", label: "Following" },
    ],
  },
  {
    title: "Guides & Locations",
    links: [
      { href: "/guides", label: "All Guides" },
      { href: "/guides/google-business-profile-alternative", label: "Google Business Profile Alternative" },
      { href: "/guides/business-near-me", label: "Business Near Me" },
      { href: "/locations", label: "Browse by City" },
      { href: "/discover", label: "Discover Worldwide" },
      { href: "/about", label: "About OrizzonSearch" },
    ],
  },
];

export function SiteFooter() {
  return (
    <footer className="mt-12 bg-navy-950 text-white">
      <div className="mx-auto grid max-w-7xl gap-8 px-4 py-10 sm:grid-cols-2 lg:grid-cols-5 lg:px-6">
        <div>
          <p className="text-lg font-extrabold">
            OrizzonSearch <span className="text-accent-400">Business</span>
          </p>
          <p className="mt-2 max-w-xs text-sm text-white/60">
            OrizzonSearch is an online business directory. Find businesses near you, browse by city or category, and list your business to get discovered online.
          </p>
        </div>
        {COLS.map((col) => (
          <nav key={col.title} aria-label={col.title}>
            <p className="mb-3 text-sm font-bold uppercase tracking-wider text-white/80">{col.title}</p>
            <ul className="space-y-2">
              {col.links.map((l) => (
                <li key={l.href}>
                  <Link href={l.href} className="text-sm text-white/60 hover:text-white">{l.label}</Link>
                </li>
              ))}
            </ul>
          </nav>
        ))}
      </div>
      <div className="border-t border-white/10 py-4 text-center text-xs text-white/50">
        <p className="mb-2 space-x-4">
          <Link href="/contact" className="hover:text-white">Contact</Link>
          <Link href="/privacy" className="hover:text-white">Privacy Policy</Link>
          <Link href="/terms" className="hover:text-white">Terms of Service</Link>
        </p>
        &copy; 2026 OrizzonSearch Business. All rights reserved.
      </div>
    </footer>
  );
}