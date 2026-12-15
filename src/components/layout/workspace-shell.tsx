"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import type { ReactNode } from "react";
import {
  BarChart3, Building2, Calendar, CreditCard, Images, LayoutGrid, Megaphone,
  ScrollText, Settings, Tags, Users, Wallet, type LucideIcon,
} from "lucide-react";
import { Badge } from "@/components/ui";
import { cn } from "@/lib/utils";

const ICONS: Record<string, LucideIcon> = {
  overview: LayoutGrid, businesses: Building2, media: Images, analytics: BarChart3,
  events: Calendar, promotions: Megaphone, payments: CreditCard, settings: Settings,
  listings: Building2, advertising: Megaphone, finance: Wallet, pricing: Tags,
  users: Users, "audit-logs": ScrollText,
};

export type WorkspaceItem = { href: string; label: string; icon: string };

export function WorkspaceShell({ title, badge, items, userEmail, children }: { title: string; badge?: string; items: WorkspaceItem[]; userEmail: string; children: ReactNode }) {
  const pathname = usePathname();
  return (
    <div className="mx-auto flex w-full max-w-7xl">
      <aside className="sticky top-16 hidden h-[calc(100dvh-4rem)] w-60 shrink-0 border-r border-line bg-white p-4 md:block lg:top-20 lg:h-[calc(100dvh-5rem)]">
        <p className="text-sm font-extrabold text-navy-900">{title}</p>
        {badge ? <Badge tone="primary" className="mt-1">{badge}</Badge> : null}
        <p className="mt-1 truncate text-xs text-navy-600">{userEmail}</p>
        <nav aria-label={title} className="mt-4 space-y-1">
          {items.map((item) => {
            const Icon = ICONS[item.icon] ?? LayoutGrid;
            const active = pathname === item.href;
            return (
              <Link
                key={item.href}
                href={item.href}
                aria-current={active ? "page" : undefined}
                className={cn("flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium", active ? "bg-primary-50 text-primary-700" : "text-navy-700 hover:bg-soft")}
              >
                <Icon className="size-4" aria-hidden /> {item.label}
              </Link>
            );
          })}
        </nav>
      </aside>
      <div className="min-w-0 flex-1 bg-soft">
        <div className="no-scrollbar flex gap-1 overflow-x-auto border-b border-line bg-white px-3 py-2 md:hidden">
          {items.map((item) => (
            <Link
              key={item.href}
              href={item.href}
              className={cn("whitespace-nowrap rounded-full px-3 py-1.5 text-xs font-semibold", pathname === item.href ? "bg-primary-600 text-white" : "bg-soft text-navy-700")}
            >
              {item.label}
            </Link>
          ))}
        </div>
        <div className="p-4 md:p-8">{children}</div>
      </div>
    </div>
  );
}