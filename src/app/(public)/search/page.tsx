import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { MapPin, Search as SearchIcon, Star, BadgeCheck, SlidersHorizontal } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { searchBusinesses, type SearchInput, type SearchResult } from "@/lib/search/actions";
import { ButtonLink, Card, SectionHeader } from "@/components/ui";
import { SearchClient } from "./client";

export const metadata: Metadata = { title: "Search businesses", robots: { index: false, follow: true } };

async function getCategories() {
  const supabase = await createClient();
  const { data } = await supabase.from("business_categories").select("id,name,slug").eq("is_active", true).order("sort_order");
  return data ?? [];
}

export default async function SearchPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const sp = await searchParams;
  const input: SearchInput = {
    q: typeof sp.q === "string" ? sp.q : undefined,
    categoryId: typeof sp.categoryId === "string" ? sp.categoryId : undefined,
    location: typeof sp.location === "string" ? sp.location : undefined,
    country: typeof sp.country === "string" ? sp.country : undefined,
    nearMeLat: typeof sp.nearMeLat === "string" ? Number(sp.nearMeLat) : undefined,
    nearMeLng: typeof sp.nearMeLng === "string" ? Number(sp.nearMeLng) : undefined,
    radiusKm: typeof sp.radiusKm === "string" ? Number(sp.radiusKm) : undefined,
    verifiedOnly: sp.verifiedOnly === "on" || sp.verifiedOnly === "true",
    openNow: sp.openNow === "on" || sp.openNow === "true",
    page: typeof sp.page === "string" ? Number(sp.page) || 1 : 1,
    pageSize: 12,
  };

  const [categories, results] = await Promise.all([getCategories(), searchBusinesses(input)]);

  return (
    <>
      <div className="border-b border-line bg-soft">
        <div className="mx-auto max-w-7xl px-4 py-5 lg:px-6">
          <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">
            {input.q ? `Results for "${input.q}"` : "All businesses"}
          </h1>
          <p className="mt-1 text-sm text-navy-600">
            {results.total} business{results.total === 1 ? "" : "es"} found
          </p>
        </div>
      </div>
      <div className="mx-auto max-w-7xl px-4 py-6 lg:px-6">
        <SearchClient categories={categories} initial={results} />
      </div>
    </>
  );
}