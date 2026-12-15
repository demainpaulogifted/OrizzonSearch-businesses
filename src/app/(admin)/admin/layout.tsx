import { requireAdmin } from "@/lib/auth/guards";
import { WorkspaceShell, type WorkspaceItem } from "@/components/layout/workspace-shell";

const ITEMS: WorkspaceItem[] = [
  { href: "/admin", label: "Overview", icon: "overview" },
  { href: "/admin/listings", label: "Listings", icon: "listings" },
  { href: "/admin/events", label: "Events", icon: "events" },
  { href: "/admin/advertising", label: "Advertising", icon: "advertising" },
  { href: "/admin/finance", label: "Finance", icon: "finance" },
  { href: "/admin/pricing", label: "Pricing", icon: "pricing" },
  { href: "/admin/settings", label: "Settings", icon: "settings" },
  { href: "/admin/users", label: "Users", icon: "users" },
  { href: "/admin/analytics", label: "Analytics", icon: "analytics" },
  { href: "/admin/audit-logs", label: "Audit Logs", icon: "audit-logs" },
];

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const user = await requireAdmin();
  return (
    <WorkspaceShell title="Administration" badge="Restricted" items={ITEMS} userEmail={user.email ?? ""}>
      {children}
    </WorkspaceShell>
  );
}