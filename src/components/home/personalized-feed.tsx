"use client";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import Link from "next/link";
import { getSeen, markSeen, visitSeed, orderKey } from "@/lib/personalize";

type B = { slug: string; name: string; category?: string; photo?: string; verified?: boolean; created_at?: string | null };

function Card({ b, isNew }: { b: B; isNew: boolean }) {
  return (
    <Link href={`/${b.slug}`} className="group overflow-hidden rounded-xl border border-line bg-white transition hover:shadow-md">
      <div className="relative h-36 bg-soft">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={b.photo} alt={b.name} className="size-full object-cover" />
        {isNew && <span className="absolute left-2 top-2 rounded-full bg-brand-600 px-2 py-0.5 text-[10px] font-bold text-white">New</span>}
      </div>
      <div className="p-3">
        <p className="line-clamp-1 text-sm font-bold text-navy-900 group-hover:text-brand-700">{b.name}</p>
        <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{b.category}{b.verified ? " Â· Verified" : ""}</p>
      </div>
    </Link>
  );
}

export function PersonalizedFeed({ businesses, children }: { businesses: B[]; children?: ReactNode }) {
  const [featured, setFeatured] = useState<B[]>(businesses.slice(0, 6));
  const [more, setMore] = useState<B[]>(businesses.slice(6, 46));
  const [newSet, setNewSet] = useState<Set<string>>(new Set());
  useEffect(() => {
    const seen = getSeen(); const seed = visitSeed();
    const unseen = businesses.filter((b) => !seen.has(b.slug));
    const seenB = businesses.filter((b) => seen.has(b.slug));
    const ts = (b: B) => Date.parse(b.created_at || "") || 0;
    unseen.sort((a, b) => (ts(b) - ts(a)) || (orderKey(a.slug, seed) - orderKey(b.slug, seed)));
    seenB.sort((a, b) => orderKey(a.slug, seed) - orderKey(b.slug, seed));
    const combined = [...unseen, ...seenB];
    const f = combined.slice(0, 6); const m = combined.slice(6, 46);
    setFeatured(f); setMore(m);
    const ns = new Set<string>(); const now = Date.now();
    [...f, ...m].forEach((b) => { if (!seen.has(b.slug) && now - ts(b) < 14 * 86400000) ns.add(b.slug); });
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
