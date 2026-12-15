"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState, type ReactNode } from "react";
import {
  Bell, Building2, Calendar, ChevronDown, ChevronRight, Heart, Home, LayoutGrid,
  LogOut, Menu, MessageSquareText, MoreHorizontal, PlusCircle, ShieldCheck,
  Trophy, User as UserIcon, UserPlus, X,
} from "lucide-react";
import { signOut } from "@/lib/auth/actions";
import { ButtonLink, buttonClasses } from "@/components/ui";
import { cn } from "@/lib/utils";

export type HeaderUser = { email: string; name: string | null } | null;

function useOutside(onClose: () => void) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    function onDown(e: MouseEvent) {
      if (ref.current && !ref.current.contains(e.target as Node)) onClose();
    }
    function onKey(e: KeyboardEvent) {
      if (e.key === "Escape") onClose();
    }
    document.addEventListener("mousedown", onDown);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onDown);
      document.removeEventListener("keydown", onKey);
    };
  }, [onClose]);
  return ref;
}

function Dropdown({ label, panel, wide = false }: { label: ReactNode; panel: ReactNode; wide?: boolean }) {
  const [open, setOpen] = useState(false);
  const ref = useOutside(() => setOpen(false));
  return (
    <div ref={ref} className="relative">
      <button type="button" aria-expanded={open} onClick={() => setOpen((o) => !o)} className="flex items-center gap-1 rounded-lg p-2 text-sm font-medium text-navy-700 hover:bg-soft">
        {label}
      </button>
      {open && (
        <div className={cn("absolute right-0 top-full z-50 mt-1 rounded-xl border border-line bg-white p-2 shadow-xl", wide ? "w-64" : "w-60")} onClick={() => setOpen(false)}>
          {panel}
        </div>
      )}
    </div>
  );
}

function MenuLink({ href, icon, children }: { href: string; icon?: ReactNode; children: ReactNode }) {
  return (
    <Link href={href} className="flex items-center gap-2 rounded-lg px-3 py-2 text-sm text-navy-900 hover:bg-soft">
      {icon}
      {children}
    </Link>
  );
}

function BellMenu({ count = 0 }: { count?: number }) {
  return (
    <Dropdown
      label={
        <span className="relative" aria-label="Notifications">
          <Bell className="size-5" />
          {count > 0 && (
            <span className="absolute -right-1.5 -top-1.5 grid size-4 place-items-center rounded-full bg-red-500 text-[10px] font-bold text-white">
              {count}
            </span>
          )}
        </span>
      }
      panel={
        <div className="px-3 py-4 text-center">
          <Bell className="mx-auto mb-2 size-6 text-navy-100" />
          <p className="text-sm font-medium text-navy-900">You are all caught up</p>
          <p className="mt-1 text-xs text-navy-600">Account, listing and payment notifications arrive here in later phases.</p>
        </div>
      }
    />
  );
}

const NAV = [
  { href: "/", label: "Home", icon: Home },
  { href: "/categories", label: "Categories", icon: LayoutGrid, chevron: true },
  { href: "/top-businesses", label: "Top Businesses", icon: Trophy },
  { href: "/dashboard/businesses", label: "Add Business", icon: PlusCircle },
];

export function DesktopNav({ isAdmin }: { isAdmin: boolean }) {
  const pathname = usePathname();
  return (
    <nav aria-label="Primary" className="hidden items-center gap-1 lg:flex">
      {NAV.map((item) => {
        const active = pathname === item.href;
        const Icon = item.icon;
        return (
          <Link
            key={item.href}
            href={item.href}
            aria-current={active ? "page" : undefined}
            className={cn("relative flex flex-col items-center gap-0.5 px-3 py-1.5 text-sm font-semibold", active ? "text-primary-700" : "text-navy-700 hover:text-brand-700")}
          >
            <span className="flex items-center gap-1">
              <Icon className="size-5" aria-hidden />
              {"chevron" in item && item.chevron ? <ChevronDown className="size-3.5" /> : null}
            </span>
            {item.label}
            {active && <span className="absolute -bottom-1 left-3 right-3 h-0.5 rounded-full bg-primary-600" aria-hidden />}
          </Link>
        );
      })}
      <Dropdown
        label={
          <span className="flex flex-col items-center gap-0.5 px-1 text-sm font-semibold text-navy-700">
            <span className="flex items-center gap-1">
              <MoreHorizontal className="size-5" />
              <ChevronDown className="size-3.5" />
            </span>
            More
          </span>
        }
        panel={
          <>
            <MenuLink href="/events" icon={<Calendar className="size-4 text-brand-600" />}>Events</MenuLink>
            <MenuLink href="/saved" icon={<Heart className="size-4 text-brand-600" />}>Saved Businesses</MenuLink>
            <MenuLink href="/following" icon={<UserPlus className="size-4 text-brand-600" />}>Following</MenuLink>
            <MenuLink href="/reviews" icon={<MessageSquareText className="size-4 text-brand-600" />}>My Reviews</MenuLink>
          </>
        }
      />
      {isAdmin && (
        <Link href="/admin" className="ml-1 inline-flex items-center gap-1.5 rounded-lg bg-navy-900 px-3 py-2 text-sm font-semibold text-white hover:bg-navy-950">
          <ShieldCheck className="size-4 text-accent-400" /> Admin
        </Link>
      )}
    </nav>
  );
}

export function HeaderActions({ user, isAdmin }: { user: HeaderUser; isAdmin: boolean }) {
  return (
    <div className="hidden items-center gap-1 lg:flex">
      <BellMenu />
      {user ? (
        <Dropdown
          label={
            <span className="flex items-center gap-1">
              <span className="grid size-9 place-items-center rounded-full bg-primary-600 text-sm font-bold text-white">
                {(user.name ?? user.email).charAt(0).toUpperCase()}
              </span>
              <ChevronDown className="size-4 text-navy-600" />
            </span>
          }
          panel={
            <>
              <div className="border-b border-line px-3 pb-2 pt-1">
                <p className="truncate text-sm font-semibold text-navy-900">{user.name ?? "My account"}</p>
                <p className="truncate text-xs text-navy-600">{user.email}</p>
              </div>
              <div className="pt-1">
                <MenuLink href="/account" icon={<UserIcon className="size-4 text-brand-600" />}>Account</MenuLink>
                <MenuLink href="/dashboard" icon={<Building2 className="size-4 text-brand-600" />}>Business Workspace</MenuLink>
                <MenuLink href="/saved" icon={<Heart className="size-4 text-brand-600" />}>Saved</MenuLink>
                {isAdmin && <MenuLink href="/admin" icon={<ShieldCheck className="size-4 text-brand-600" />}>Admin</MenuLink>}
                <form action={signOut}>
                  <button type="submit" className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-sm text-red-600 hover:bg-red-50">
                    <LogOut className="size-4" /> Sign out
                  </button>
                </form>
              </div>
            </>
          }
        />
      ) : (
        <>
          <ButtonLink href="/login" variant="ghost" size="sm">Sign in</ButtonLink>
          <ButtonLink href="/signup" size="sm">Join free</ButtonLink>
        </>
      )}
    </div>
  );
}

export function MobileHeaderActions({ user, isAdmin = false }: { user: HeaderUser; isAdmin?: boolean }) {
  const [open, setOpen] = useState(false);
  const pathname = usePathname();
  useEffect(() => setOpen(false), [pathname]);

  return (
    <div className="flex items-center gap-1 lg:hidden">
      <BellMenu />
      <button type="button" aria-expanded={open} aria-label={open ? "Close menu" : "Open menu"} onClick={() => setOpen((o) => !o)} className="rounded-lg p-2 text-navy-700 hover:bg-soft">
        {open ? <X className="size-6" /> : <Menu className="size-6" />}
      </button>
      {open && (
        <div className="fixed inset-x-0 bottom-0 top-16 z-40 overflow-y-auto border-t border-line bg-white p-4">
          <nav aria-label="Mobile menu" className="space-y-1">
            {[
              { href: "/", label: "Home" },
              { href: "/categories", label: "Categories" },
              { href: "/top-businesses", label: "Top Businesses" },
              { href: "/events", label: "Events" },
              { href: "/dashboard/businesses", label: "Add Business" },
              { href: "/saved", label: "Saved Businesses" },
              { href: "/following", label: "Following" },
              { href: "/reviews", label: "My Reviews" },
              { href: "/account", label: "My Account" },
              { href: "/dashboard", label: "Business Workspace" },
              ...(isAdmin ? [{ href: "/admin", label: "Admin Dashboard" }] : []),
            ].map((l) => (
              <Link key={l.href} href={l.href} className="flex items-center justify-between rounded-lg px-3 py-3 text-[15px] font-medium text-navy-900 hover:bg-soft">
                {l.label}
                <ChevronRight className="size-4 text-navy-600" />
              </Link>
            ))}
            <div className="pt-3">
              {user ? (
                <form action={signOut}>
                  <button type="submit" className={buttonClasses("outline", "md", "w-full")}>
                    <LogOut className="size-4" /> Sign out ({user.email})
                  </button>
                </form>
              ) : (
                <div className="grid grid-cols-2 gap-2">
                  <ButtonLink href="/login" variant="outline">Sign in</ButtonLink>
                  <ButtonLink href="/signup">Join free</ButtonLink>
                </div>
              )}
            </div>
          </nav>
        </div>
      )}
    </div>
  );
}