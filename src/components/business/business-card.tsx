import Image from "next/image";
import Link from "next/link";
import { ArrowRight, BadgeCheck, MapPin, Star, Store } from "lucide-react";
import { Card, Stars, buttonClasses } from "@/components/ui";

export function regionName(code?: string | null): string {
  if (!code) return "";
  try { return new Intl.DisplayNames(["en"], { type: "region" }).of(code) ?? code; } catch { return code; }
}

export function compactCount(n: number): string {
  if (n >= 1000) return (n / 1000).toFixed(1).replace(/\.0$/, "") + "k";
  return String(n);
}

export function BusinessCard({
  name, slug, photo, rating, reviews, reviewsLabel, location, topRated, verified, tagline, sample,
}: {
  name: string; slug: string; photo?: string | null;
  rating?: number | null; reviews?: number | null; reviewsLabel?: string | null;
  location?: string | null; topRated?: boolean; verified?: boolean;
  tagline?: string | null; sample?: boolean;
}) {
  const label = reviewsLabel ?? (reviews != null ? compactCount(reviews) : "0");
  return (
    <Card className="group flex h-full flex-col overflow-hidden rounded-xl shadow-[0_1px_2px_rgba(11,31,58,0.06),0_10px_28px_-14px_rgba(11,31,58,0.22)] transition-all duration-200 hover:-translate-y-0.5">
      <Link href={`/biz/${slug}`} className="block">
        <div className="relative aspect-[12/5]">
          {photo ? (
            <Image src={photo} alt={name} fill sizes="(max-width:768px) 50vw, 25vw" className="object-cover transition-transform duration-300 group-hover:scale-105" />
          ) : (
            <div className="grid h-full place-items-center bg-gradient-to-br from-primary-50 via-soft to-brand-50">
              <Store className="size-10 text-primary-600/50" aria-hidden />
            </div>
          )}
          {topRated && (
            <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2 py-0.5 text-[10px] font-bold text-white shadow">
              Top Rated <Star className="size-3.5 fill-accent-400 text-accent-400" aria-hidden />
            </span>
          )}
          {sample && (
            <span className="absolute left-3 top-3 rounded bg-navy-950/50 px-1.5 py-0.5 text-[10px] font-medium text-white/90">Sample</span>
          )}
        </div>
        <div className="space-y-1 p-2.5 pb-1.5 md:p-3 md:pb-2">
          <div className="flex items-start justify-between gap-1">
            <h3 className="line-clamp-1 text-[13px] font-extrabold leading-snug text-navy-900 group-hover:text-brand-700 md:text-[15px]">{name}</h3>
            {verified && <BadgeCheck className="size-4 shrink-0 text-brand-600" aria-hidden />}
          </div>
          {tagline && <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{tagline}</p>}
          <Stars rating={rating ?? 0.1} reviewsLabel={label} />
          <p className="flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
            <MapPin className="size-3.5 shrink-0 text-primary-600" aria-hidden /> {location || "Address on profile"}
          </p>
        </div>
      </Link>
      <div className="mt-auto flex justify-end px-2.5 pb-2.5 pt-1 md:px-3 md:pb-3">
        <Link href={`/biz/${slug}`} className={buttonClasses("outlinePrimary", "sm", "h-7 max-w-full gap-1 whitespace-nowrap px-2.5 text-[11px] md:h-8 md:px-3 md:text-xs")}>
          View Business
          <ArrowRight className="size-4" />
        </Link>
      </div>
    </Card>
  );
}