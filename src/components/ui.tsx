import Link from "next/link";
import { Star } from "lucide-react";
import type { ButtonHTMLAttributes, InputHTMLAttributes, ReactNode, SelectHTMLAttributes, TextareaHTMLAttributes } from "react";
import { cn } from "@/lib/utils";

type Variant = "primary" | "brand" | "outline" | "outlinePrimary" | "ghost" | "accent";
type Size = "sm" | "md" | "lg";

export function buttonClasses(variant: Variant = "primary", size: Size = "md", className?: string) {
  return cn(
    "inline-flex items-center justify-center gap-2 rounded-lg font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary-600 disabled:pointer-events-none disabled:opacity-50",
    size === "sm" && "h-9 px-3 text-sm",
    size === "md" && "h-11 px-4 text-sm",
    size === "lg" && "h-12 px-6 text-base",
    variant === "primary" && "bg-primary-600 text-white hover:bg-primary-700",
    variant === "brand" && "bg-brand-600 text-white hover:bg-brand-700",
    variant === "outline" && "border border-line bg-white text-navy-900 hover:bg-soft",
    variant === "outlinePrimary" && "rounded-full border border-primary-600 bg-white text-primary-700 hover:bg-primary-50",
    variant === "ghost" && "text-navy-700 hover:bg-soft",
    variant === "accent" && "bg-accent-400 text-navy-950 hover:bg-accent-500",
    className
  );
}

export function Button({ variant = "primary", size = "md", className, ...props }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; size?: Size }) {
  return <button className={buttonClasses(variant, size, className)} {...props} />;
}

export function ButtonLink({ href, variant = "primary", size = "md", className, children }: { href: string; variant?: Variant; size?: Size; className?: string; children: ReactNode }) {
  return (
    <Link href={href} className={buttonClasses(variant, size, className)}>
      {children}
    </Link>
  );
}

export function Input({ className, ...props }: InputHTMLAttributes<HTMLInputElement>) {
  return (
    <input
      className={cn("h-11 w-full rounded-lg border border-line bg-white px-3 text-sm text-navy-900 placeholder:text-navy-600/50 focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30", className)}
      {...props}
    />
  );
}

export function Select({ className, ...props }: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select
      className={cn("h-11 w-full rounded-lg border border-line bg-white px-3 text-sm text-navy-900 focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30", className)}
      {...props}
    />
  );
}

export function Textarea({ className, ...props }: TextareaHTMLAttributes<HTMLTextAreaElement>) {
  return (
    <textarea
      className={cn("w-full rounded-lg border border-line bg-white px-3 py-2 text-sm text-navy-900 placeholder:text-navy-600/50 focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30", className)}
      {...props}
    />
  );
}

export function Field({ label, htmlFor, error, children }: { label: string; htmlFor: string; error?: string | null; children: ReactNode }) {
  return (
    <div className="space-y-1.5">
      <label htmlFor={htmlFor} className="block text-sm font-medium text-navy-900">{label}</label>
      {children}
      {error ? <p className="text-xs text-red-600">{error}</p> : null}
    </div>
  );
}

export function Card({ className, children }: { className?: string; children: ReactNode }) {
  return <div className={cn("rounded-xl border border-line bg-white", className)}>{children}</div>;
}

export function Badge({ tone = "neutral", className, children }: { tone?: "neutral" | "brand" | "accent" | "success" | "danger" | "primary"; className?: string; children: ReactNode }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-[11px] font-semibold",
        tone === "neutral" && "bg-soft text-navy-700",
        tone === "brand" && "bg-brand-50 text-brand-700",
        tone === "accent" && "bg-accent-400/25 text-yellow-700",
        tone === "success" && "bg-green-50 text-green-700",
        tone === "danger" && "bg-red-50 text-red-700",
        tone === "primary" && "bg-primary-50 text-primary-700",
        className
      )}
    >
      {children}
    </span>
  );
}

export function Skeleton({ className }: { className?: string }) {
  return <div className={cn("animate-pulse rounded-lg bg-navy-100/60", className)} />;
}

export function Spinner({ className }: { className?: string }) {
  return <span aria-hidden className={cn("inline-block size-4 animate-spin rounded-full border-2 border-current border-t-transparent", className)} />;
}

export function SectionHeader({ title, subtitle, icon, action }: { title: string; subtitle?: string; icon?: ReactNode; action?: ReactNode }) {
  return (
    <div className="mb-3 flex items-end justify-between gap-3 md:mb-4">
      <div className="flex items-center gap-2">
        {icon}
        <div>
          <h2 className="text-base font-extrabold text-navy-900 md:text-xl">{title}</h2>
          {subtitle ? <p className="text-xs text-navy-600 md:text-sm">{subtitle}</p> : null}
        </div>
      </div>
      {action}
    </div>
  );
}

export function Stars({ rating, reviewsLabel }: { rating: number; reviewsLabel?: string }) {
  if (!(rating > 0)) {
    return (
      <span className="inline-flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
        <Star className="size-3.5 text-navy-300" aria-hidden />
        <span className="font-bold text-navy-600">New</span>
        <span className="text-navy-600/90">(No reviews yet)</span>
      </span>
    );
  }
  return (
    <span className="inline-flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
      <Star className="size-3.5 fill-accent-400 text-accent-400" aria-hidden />
      <span className="font-bold text-amber-600">{rating.toFixed(1)}</span>
      {reviewsLabel ? <span className="text-navy-600/90">({reviewsLabel} reviews)</span> : null}
    </span>
  );
}

export function Logo({ withTagline = false }: { withTagline?: boolean }) {
  return (
    <Link href="/" className="flex items-center gap-2.5" aria-label="OrizzonSearch Business home">
      <svg viewBox="0 0 40 40" className="size-10 shrink-0" aria-hidden>
        <circle cx="18" cy="18" r="16" fill="#2563EB" />
        <rect x="9" y="18" width="4" height="8" rx="1" fill="#fff" />
        <rect x="15.5" y="13" width="4" height="13" rx="1" fill="#fff" />
        <rect x="22" y="9" width="4" height="17" rx="1" fill="#fff" />
        <rect x="27" y="29" width="11" height="5" rx="2.5" transform="rotate(45 27 29)" fill="#2563EB" />
      </svg>
      <span className="leading-tight">
        <span className="block text-lg font-extrabold tracking-tight">
          <span className="text-navy-900">Orizzon</span>
          <span className="text-brand-600">Search</span>
        </span>
        <span className="block text-sm font-extrabold text-primary-600">Business</span>
      </span>
      {withTagline && (
        <span className="ml-3 hidden border-l border-line pl-3 text-xs text-navy-600 xl:block">
          Find • Discover • Connect
        </span>
      )}
    </Link>
  );
}