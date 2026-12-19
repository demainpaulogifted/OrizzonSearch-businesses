"use client";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import { BusinessCard as SharedBusinessCard } from "@/components/business/business-card";
import { getSeen, markSeen } from "@/lib/personalize";

type B = { slug: string; name: string; category?: string; location?: string; photo?: string; verified?: boolean; created_at?: string | null };

function FeedCard({ b, isNew }: { b: B; isNew: boolean }) {
  return (
    <SharedBusinessCard
      name={b.name}
      slug={b.slug}
      photo={b.photo}
      location={b.location}
      verified={b.verified}
      tagline={b.category}
      isNew={isNew}
    />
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
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3">{featured.map((b) => <FeedCard key={b.slug} b={b} isNew={newSet.has(b.slug)} />)}</div>
      </section>
      {children}
      <section className="mt-8">
        <h2 className="mb-3 text-lg font-extrabold text-navy-900">More to explore</h2>
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3">{more.map((b) => <FeedCard key={b.slug} b={b} isNew={newSet.has(b.slug)} />)}</div>
      </section>
    </>
  );
}
