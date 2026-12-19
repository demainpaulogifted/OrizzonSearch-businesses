"use client";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import Link from "next/link";
import { getSeen, markSeen } from "@/lib/personalize";

type B = { slug: string; name: string; category?: string; location?: string; photo?: string; verified?: boolean; created_at?: string | null };

function Card({ b, isNew }: { b: B; isNew: boolean }) {
  const profileUrl = `/${b.slug}`;
  return (
    <article className="group overflow-hidden rounded-xl border border-line bg-white transition hover:shadow-md">
      <Link href={profileUrl} className="block">
        <div className="relative h-36 bg-soft">
          <img src={b.photo} alt={b.name} className="size-full object-cover" />
          {isNew && <span className="absolute left-2 top-2 rounded-full bg-brand-600 px-2 py-0.5 text-[10px] font-bold text-white">New</span>}
        </div>
        <div className="p-3">
          <p className="line-clamp-1 text-sm font-bold text-navy-900 group-hover:text-brand-700">{b.name}</p>
          <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{b.category}{b.verified ? " · Verified" : ""}</p>
        </div>
      </Link>
      <div className="grid grid-cols-2 gap-2 px-3 pb-3">
        <Link href={`${profileUrl}#reviews`} className="inline-flex h-8 items-center justify-center rounded-lg border border-primary-600 px-2 text-[11px] font-semibold text-primary-700 transition hover:bg-primary-50">
          Review
        </Link>
        <Link href={profileUrl} className="inline-flex h-8 items-center justify-center rounded-lg bg-primary-600 px-2 text-[11px] font-semibold text-white transition hover:bg-primary-700">
          View Business
        </Link>
      </div>
    </article>
  );
}
export function PersonalizedFeed({ businesses, children }: { businesses: B[]; children?: ReactNode }) {
  const [featured, setFeatured] = useState<B[]>(businesses.slice(0, 6));
  const [more, setMore] = useState<B[]>(businesses.slice(6, 46));
  const [newSet, setNewSet] = useState<Set<string>>(new Set());

  useEffect(() => {
    const seen = getSeen();
    const now = Date.now();
    const fourteenDays = 14 * 24 * 60 * 60 * 1000;

    const unseen = businesses.filter((b) => !seen.has(b.slug));
    const seenList = businesses.filter((b) => seen.has(b.slug));

    unseen.sort((a, b) => {
      const ta = Date.parse(a.created_at || "0");
      const tb = Date.parse(b.created_at || "0");
      const isRecentA = (now - ta) < fourteenDays;
      const isRecentB = (now - tb) < fourteenDays;
      if (isRecentA && isRecentB) return tb - ta;
      if (isRecentA) return -1;
      if (isRecentB) return 1;
      return Math.random() - 0.5;
    });

    seenList.sort(() => Math.random() - 0.5);

    const combined = [...unseen, ...seenList];
    const f = combined.slice(0, 6);
    const m = combined.slice(6, 46);
    setFeatured(f);
    setMore(m);

    const ns = new Set<string>();
    [...f, ...m].forEach((b) => {
      const ts = Date.parse(b.created_at || "0");
      if (!seen.has(b.slug) && (now - ts) < fourteenDays) ns.add(b.slug);
    });
    setNewSet(ns);

    markSeen([...f, ...m].map((b) => b.slug));
  }, [businesses]);

  return (
    <>
      <section className="pt-8">
        <h2 className="mb-3 text-lg font-extrabold text-navy-900">Featured Business</h2>
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3">{featured.map((b) => <Card key={b.slug} b={b} isNew={newSet.has(b.slug)} />)}</div>
      </section>
      {children}
      <section className="mt-8">
        <h2 className="mb-3 text-lg font-extrabold text-navy-900">More to explore</h2>
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3">{more.map((b) => <Card key={b.slug} b={b} isNew={newSet.has(b.slug)} />)}</div>
      </section>
    </>
  );
}
