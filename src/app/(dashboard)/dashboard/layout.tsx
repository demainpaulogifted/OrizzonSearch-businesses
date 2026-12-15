import { requireUser } from "@/lib/auth/guards";
import { WorkspaceShell, type WorkspaceItem } from "@/components/layout/workspace-shell";

const ITEMS: WorkspaceItem[] = [
  { href: "/dashboard", label: "Overview", icon: "overview" },
  { href: "/dashboard/businesses", label: "My Businesses", icon: "businesses" },
  { href: "/dashboard/media", label: "Media", icon: "media" },
  { href: "/dashboard/analytics", label: "Analytics", icon: "analytics" },
  { href: "/dashboard/events", label: "Events", icon: "events" },
  { href: "/dashboard/promotions", label: "Promotions", icon: "promotions" },
  { href: "/dashboard/payments", label: "Payments", icon: "payments" },
  { href: "/dashboard/settings", label: "Settings", icon: "settings" },
];

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  const user = await requireUser("/dashboard");
  return (
    <WorkspaceShell title="Business Workspace" items={ITEMS} userEmail={user.email ?? ""}>
      {children}
    </WorkspaceShell>
  );
}