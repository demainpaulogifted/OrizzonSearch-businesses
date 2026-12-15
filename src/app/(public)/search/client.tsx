"use client";

import { useEffect, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import Image from "next/image";
import { BadgeCheck, Map as MapIcon, Star, MapPin, List } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { searchBusinesses, type SearchInput, type SearchOutput, type SearchResult } from "@/lib/search/actions";
import { BusinessMap, type MapPoint } from "@/components/map/business-map";
import { cn } from "@/lib/utils";

export function SearchClient({
  categories, initial,
}: {
  categories: { id: string; name: string; slug: string }[];
  initial: SearchOutput;
}) {
  const router = useRouter();
  const sp = useSearchParams();
  const [view, setView] = useState<"list" | "map">("list");
  const [focus, setFocus] = useState<string | null>(null);
  const [results, setResults] = useState(initial);
  const [loading, setLoading] = useState(false);

  function pushUpdate(patch: Partial<SearchInput>) {
    const params = new URLSearchParams();
    const next = { ...results.input, ...patch, page: 1 };
    (Object.keys(next) as (keyof SearchInput)[]).forEach((k) => {
      const v = next[k];
      if (v !== undefined && v !== null && v !== "" && v !== false) params.set(k, String(v));
    });
    router.push(`/search?${params.toString()}`);
  }

  async function clientSearch(patch: Partial<SearchInput>) {
    setLoading(true);
    try {
      const r = await searchBusinesses({ ...results.input, ...patch, page: 1 });
      setResults(r);
    } finally {
      setLoading(false);
    }
  }

  const points: MapPoint[] = results.items
    .filter((i) => i.latitude != null && i.longitude != null)
    .map((i) => ({
      id: i.id, name: i.name, slug: i.slug,
      lat: i.latitude!, lng: i.longitude!,
      verified: i.verificationStatus === "verified",
    }));

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <div className="space-y-3">
        <Card className="p-4">
          <div className="grid gap-3 md:grid-cols-[1fr_200px]">
            <input
              defaultValue={results.input.q ?? ""}
              placeholder="Search business names, services, productsâ€¦"
              onKeyDown={(e) => {
                if (e.key === "Enter") pushUpdate({ q: e.currentTarget.value });
              }}
              className="h-11 w-full rounded-lg border border-line bg-white px-3 text-sm focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30"
            />
            <input
              defaultValue={results.input.location ?? ""}
              placeholder="City or area"
              onKeyDown={(e) => {
                if (e.key === "Enter") pushUpdate({ location: e.currentTarget.value });
              }}
              className="h-11 w-full rounded-lg border border-line bg-white px-3 text-sm focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30"
            />
          </div>
          <div className="mt-3 flex flex-wrap gap-2">
            <select
              defaultValue={results.input.categoryId ?? ""}
              onChange={(e) => pushUpdate({ categoryId: e.target.value || undefined })}
              className="h-9 rounded-lg border border-line bg-white px-2 text-sm"
            >
              <option value="">All categories</option>
              {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
            </select>
            <label className="flex h-9 items-center gap-1 rounded-lg border border-line bg-white px-2 text-xs font-semibold text-navy-700">
              <input type="checkbox" defaultChecked={!!results.input.verifiedOnly}
                onChange={(e) => pushUpdate({ verifiedOnly: e.target.checked })} />
              Verified only
            </label>
            <label className="flex h-9 items-center gap-1 rounded-lg border border-line bg-white px-2 text-xs font-semibold text-navy-700">
              <input type="checkbox" defaultChecked={!!results.input.openNow}
                onChange={(e) => pushUpdate({ openNow: e.target.checked })} />
              Open now
            </label>
            <button
              onClick={() => {
                if (!navigator.geolocation) return alert("Location not available");
                navigator.geolocation.getCurrentPosition(
                  (p) => pushUpdate({ nearMeLat: p.coords.latitude, nearMeLng: p.coords.longitude, radiusKm: 10 }),
                  () => alert("Location denied")
                );
              }}
              className="h-9 rounded-lg bg-primary-50 px-3 text-xs font-bold text-primary-700 hover:bg-primary-100"
            >
              <MapPin className="mr-1 inline size-3.5" /> Near me
            </button>
            {typeof results.input.radiusKm === "number" && (
              <select
                defaultValue={String(results.input.radiusKm ?? 10)}
                onChange={(e) => pushUpdate({ radiusKm: Number(e.target.value) })}
                className="h-9 rounded-lg border border-line bg-white px-2 text-sm"
              >
                {[1, 5, 10, 20, 30, 50].map((r) => <option key={r} value={r}>{r} km</option>)}
              </select>
            )}
          </div>
        </Card>

        <div className="flex items-center gap-1 lg:hidden">
          <Button variant={view === "list" ? "primary" : "outline"} size="sm" onClick={() => setView("list")}>
            <List className="size-4" /> List
          </Button>
          <Button variant={view === "map" ? "primary" : "outline"} size="sm" onClick={() => setView("map")}>
            <MapIcon className="size-4" /> Map
          </Button>
        </div>

        <div className={cn("space-y-3", view === "map" && "hidden lg:block")}>
          {loading && <p className="text-center text-xs text-navy-600">Loadingâ€¦</p>}
          {results.items.length === 0 && (
            <Card className="p-6 text-center">
              <p className="text-sm text-navy-600">No businesses match your search.</p>
            </Card>
          )}
          {results.items.map((item) => (
            <ResultCard key={item.id} item={item} onFocus={() => setFocus(item.id)} />
          ))}
        </div>
      </div>

      <div className={cn("h-[60vh] lg:sticky lg:top-20 lg:h-[calc(100dvh-6rem)]", view === "list" && "hidden lg:block")}>
        <Card className="h-full overflow-hidden">
          <BusinessMap points={points} focus={focus} onSelect={(slug) => {
            setFocus(slug);
            // scroll to card
            const el = document.getElementById(`card-${slug}`);
            if (el) el.scrollIntoView({ behavior: "smooth", block: "center" });
          }} />
        </Card>
      </div>
    </div>
  );
}

function ResultCard({ item, onFocus }: { item: SearchResult; onFocus: () => void }) {
  return (
    <a
      id={`card-${item.slug}`}
      href={`/biz/${item.slug}`}
      onMouseEnter={onFocus}
      className="group block overflow-hidden rounded-xl border border-line bg-white transition-shadow hover:shadow-md"
    >
      <div className="grid grid-cols-[120px_1fr] gap-3 p-3 md:grid-cols-[160px_1fr]">
        <div className="relative h-24 overflow-hidden rounded-lg bg-soft md:h-28">
          {item.coverImageUrl ? (
            <Image src={item.coverImageUrl} alt={item.name} fill className="object-cover" sizes="160px" />
          ) : item.logoUrl ? (
            <Image src={item.logoUrl} alt={item.name} fill className="object-cover" sizes="160px" />
          ) : (
            <div className="grid h-full place-items-center text-xs text-navy-600">No image</div>
          )}
        </div>
        <div className="min-w-0">
          <div className="flex items-center gap-1">
            <h3 className="truncate text-sm font-extrabold text-navy-900 group-hover:text-brand-700">{item.name}</h3>
            {item.verificationStatus === "verified" && <BadgeCheck className="size-4 shrink-0 text-brand-600" />}
          </div>
          {item.tagline && <p className="line-clamp-1 text-xs text-navy-600">{item.tagline}</p>}
          {item.categoryName && (
            <span className="mt-1 inline-block rounded-full bg-primary-50 px-2 py-0.5 text-[11px] font-semibold text-primary-700">
              {item.categoryName}
            </span>
          )}
          <div className="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-navy-600">
            {item.reviewCount > 0 && (
              <span className="inline-flex items-center gap-1">
                <Star className="size-3 fill-accent-400 text-accent-400" />
                <span className="font-semibold text-amber-600">{item.rating}</span>
                ({item.reviewCount})
              </span>
            )}
            {item.city && <span className="inline-flex items-center gap-1"><MapPin className="size-3" /> {item.city}{item.distanceKm != null && `, ${item.distanceKm} km`}</span>}
          </div>
        </div>
      </div>
    </a>
  );
}