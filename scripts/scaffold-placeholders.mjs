import { mkdirSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";

const routes = [
  ["(public)/categories", "Categories", 2, "Category browsing with image-led cards and per-category business discovery."],
  ["(public)/top-businesses", "Top Businesses", 2, "Ranked and featured business discovery with verified and featured placement rules."],
  ["(public)/events", "Events", 3, "Public event discovery: search, location/date/category filters, featured and sponsored events."],
  ["(account)/saved", "Saved Businesses", 2, "Your saved businesses, synced to your account."],
  ["(account)/reviews", "My Reviews", 2, "Reviews you have written, with edit and moderation status."],
  ["(account)/following", "Following", 2, "Businesses you follow and their updates."],
  ["(dashboard)/dashboard", "Workspace Overview", 2, "Owner overview: listings, locations, views and quick actions."],
  ["(dashboard)/dashboard/businesses", "My Businesses", 2, "Manage multiple businesses and locations, the 3-step submission wizard, plans and upgrades."],
  ["(dashboard)/dashboard/media", "Media Manager", 2, "Multi-image uploads with WebP compression, captions and categories via Supabase Storage."],
  ["(dashboard)/dashboard/analytics", "Business Analytics", 2, "Privacy-preserving profile views, call/website/direction clicks and traffic origins."],
  ["(dashboard)/dashboard/events", "Event Planner", 3, "Create events hosted by your approved, eligible business locations."],
  ["(dashboard)/dashboard/promotions", "Promotions", 3, "Promote approved events with centrally priced campaigns."],
  ["(dashboard)/dashboard/payments", "Payments", 4, "Listing fees, subscriptions and promotion payments via the shared payment system."],
  ["(dashboard)/dashboard/settings", "Workspace Settings", 2, "Business profile defaults, contacts and team access."],
  ["(admin)/admin", "Admin Overview", 5, "Operational summaries for businesses, events, promotions and payments."],
  ["(admin)/admin/listings", "Business Management", 5, "Moderate, approve, reject, suspend and verify business listings and locations."],
  ["(admin)/admin/events", "Event Management", 5, "Event approvals, moderation and featured placements."],
  ["(admin)/admin/advertising", "Advertising Manager", 5, "Campaigns, targeting, placements, budgets and analytics."],
  ["(admin)/admin/finance", "Finance", 5, "Revenue, transactions, refunds and gateway performance from real records."],
  ["(admin)/admin/pricing", "Price Settings", 5, "Versioned plans, upgrades, promotions, discounts, countries and currencies."],
  ["(admin)/admin/settings", "Platform Settings", 5, "Global defaults, country overrides and encrypted gateway credentials."],
  ["(admin)/admin/users", "User Management", 5, "Accounts, roles and permission administration with audit logging."],
  ["(admin)/admin/analytics", "Platform Analytics", 5, "Growth, engagement, conversions and geographic performance."],
  ["(admin)/admin/audit-logs", "Audit Logs", 5, "Immutable records of sensitive administrative actions. Never contains secrets."],
];

for (const [route, title, phase, description] of routes) {
  const file = join(process.cwd(), "src", "app", route, "page.tsx");
  if (existsSync(file)) { console.log("skip  " + file); continue; }
  mkdirSync(dirname(file), { recursive: true });
  const content = `import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: ${JSON.stringify(title)} };

export default function Page() {
  return (
    <PhasePlaceholder
      title=${JSON.stringify(title)}
      phase={${phase}}
      description=${JSON.stringify(description)}
    />
  );
}
`;
  writeFileSync(file, content, "utf8");
  console.log("create " + file);
}
console.log("Done. Placeholder routes created.");