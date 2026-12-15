"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Home, LayoutGrid, PlusCircle, User } from "lucide-react";
import { cn } from "@/lib/utils";

const ITEMS = [
  { href: "/", label: "Home", icon: Home },
  { href: "/categories", label: "Categories", icon: LayoutGrid },
  { href: "/dashboard/businesses", label: "Add Business", icon: PlusCircle },
  { href: "/account", label: "Profile", icon: User },
];

export function MobileBottomNav() {
  const pathname = usePathname();
  return (
    <nav aria-label="Bottom navigation" className="fixed inset-x-0 bottom-0 z-40 border-t border-line bg-white/95 pb-[env(safe-area-inset-bottom)] backdrop-blur lg:hidden">
      <div className="grid grid-cols-4">
        {ITEMS.map(({ href, label, icon: Icon }) => {
          const active = pathname === href;
          return (
            <Link
              key={href}
              href={href}
              aria-current={active ? "page" : undefined}
              className={cn("relative flex flex-col items-center gap-0.5 py-2.5 text-[11px] font-semibold", active ? "text-primary-700" : "text-navy-600")}
            >
              <Icon className="size-5" aria-hidden />
              {label}
              {active && <span className="absolute bottom-1 h-0.5 w-10 rounded-full bg-primary-600" aria-hidden />}
            </Link>
          );
        })}
      </div>
    </nav>
  );
}