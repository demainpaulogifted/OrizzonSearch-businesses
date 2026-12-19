"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { ArrowRight, BadgeCheck, MapPin, Star, Store } from "lucide-react";
import { Card, Stars, buttonClasses } from "@/components/ui";
import { createClient } from "@/lib/supabase/client";

export function regionName(code?: string | null): string {
  if (!code) return "";
  try { return new Intl.DisplayNames(["en"], { type: "region" }).of(code) ?? code; } catch { return code; }
}

export function compactCount(n: number): string {
  if (n >= 1000) return (n / 1000).toFixed(1).replace(/\.0$/, "") + "k";
  return String(n);
}

type LiveStats = { rating: number | null; count: number; location: string | null };
const liveCache = new Map<string, Promise<LiveStats>>();

function loadLive(slug: string): Promise<LiveStats> {
  const hit = liveCache.get(slug);
  if (hit) return hit;
  const task = (async (): Promise<LiveStats> => {
    const supabase = createClient();
    let rating: number | null = null;
    let count = 0;
    let location: string | null = null;
    const biz = await supabase.from("businesses").select("id").eq("slug", slug).maybeSingle();
    const id = biz.data?.id as string | undefined;
    if (id) {
      const rev = await supabase.from("reviews").select("rating").eq("business_id", id);
      if (!rev.error && Array.isArray(rev.data) && rev.data.length) {
        const scores = rev.data.map((r: any) => Number(r.rating)).filter((n: number) => Number.isFinite(n) && n > 0);
        if (scores.length) { count = scores.length; rating = scores.reduce((a: number, b: number) => a + b, 0) / scores.length; }
      }
      const loc = await supabase.from("business_locations").select("city,country_code").eq("business_id", id).eq("is_primary", true).maybeSingle();
      if (!loc.error && loc.data) {
        const parts = [loc.data.city, regionName(loc.data.country_code)].filter(Boolean);
        if (parts.length) location = parts.join(", ");
      }
    }
    return { rating, count, location };
  })();
  liveCache.set(slug, task);
  return task;
}

export function BusinessCard({
  name, slug, photo, rating, reviews, reviewsLabel, location, topRated, verified, tagline, sample, isNew,
}: {
  name: string; slug: string; photo?: string | null;
  rating?: number | null; reviews?: number | null; reviewsLabel?: string | null;
  location?: string | null; topRated?: boolean; verified?: boolean;
  tagline?: string | null; sample?: boolean; isNew?: boolean;
}) {
  const [live, setLive] = useState<LiveStats | null>(null);
  useEffect(() => {
    if (rating != null && reviews != null && location != null) return;
    let alive = true;
    loadLive(slug).then((s) => { if (alive) setLive(s); }).catch(() => {});
    return () => { alive = false; };
  }, [slug, rating, reviews, location]);

  const effRating = rating ?? live?.rating ?? null;
  const effReviews = reviews ?? live?.count ?? null;
  const effLocation = location ?? live?.location ?? null;
  const effTop = topRated ?? (effRating != null && effRating >= 4.8 && (effReviews ?? 0) >= 1);
  const label = reviewsLabel ?? (effReviews != null && effReviews > 0 ? compactCount(effReviews) : "New");

  return (
    <Card className="group flex h-[240px] flex-col overflow-hidden rounded-xl shadow-[0_1px_2px_rgba(11,31,58,0.06),0_10px_28px_-14px_rgba(11,31,58,0.22)] transition-all duration-200 hover:-translate-y-0.5 md:h-[280px]">
      <Link href={`/${slug}`} className="relative block min-h-0 flex-[2] overflow-hidden bg-soft">
        {photo ? (
          <Image src={photo} alt={name} fill sizes="(max-width:768px) 48vw, 25vw" className="object-cover object-[center_30%] transition-transform duration-300 group-hover:scale-[1.04]" />
        ) : (
          <div className="grid h-full place-items-center bg-gradient-to-br from-primary-50 via-soft to-brand-50">
            <Store className="size-10 text-primary-600/50" aria-hidden />
          </div>
        )}
        {effTop && (
          <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2 py-0.5 text-[10px] font-bold text-white shadow-sm">
            Top Rated <Star className="size-3.5 fill-accent-400 text-accent-400" aria-hidden />
          </span>
        )}
        {isNew && (
          <span className="absolute left-2 top-2 rounded-full bg-brand-600 px-2 py-0.5 text-[10px] font-bold text-white">New</span>
        )}
        {sample && (
          <span className="absolute left-2 top-2 rounded bg-navy-950/50 px-1.5 py-0.5 text-[9px] font-medium text-white/90">Sample</span>
        )}
      </Link>
      <div className="flex min-h-0 flex-1 flex-col overflow-hidden px-2.5 pt-1.5 md:px-3 md:pt-1.5">
        <div className="space-y-0.5">
          <div className="flex items-start justify-between gap-1">
            <h3 className="line-clamp-1 text-[12px] font-extrabold leading-[1.25] text-navy-900 group-hover:text-brand-700 md:text-[14px]">{name}</h3>
            {verified && <BadgeCheck className="size-3.5 shrink-0 text-brand-600" aria-hidden />}
          </div>
          {tagline && <p className="line-clamp-1 text-[10px] text-navy-600">{tagline}</p>}
          <Stars rating={effRating ?? 0} reviewsLabel={label} />
          <p className="flex items-center gap-1 text-[11px] text-navy-600 md:text-xs">
            <MapPin className="size-3.5 shrink-0 text-primary-600" aria-hidden /> {effLocation || "Address on profile"}
          </p>
        </div>
        <div className="mt-auto flex justify-end pb-1 md:pb-1.5">
          <Link href={`/${slug}`} className={buttonClasses("outlinePrimary", "sm", "h-6 max-w-full gap-1 whitespace-nowrap px-2.5 text-[11px] md:h-7 md:px-3 md:text-xs")}>
            View Business
            <ArrowRight className="size-3.5" />
          </Link>
        </div>
      </div>
    </Card>
  );
}