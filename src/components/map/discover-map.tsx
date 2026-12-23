"use client";
import { useEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import { Map as MapIcon, List as ListIcon, BadgeCheck } from "lucide-react";
import { Card, buttonClasses } from "@/components/ui";

type Biz = { id: string; name: string; slug: string; lat: number; lng: number; city: string | null; category: string | null; verified: boolean };

export function DiscoverMap({ businesses }: { businesses: Biz[] }) {
  const mapEl = useRef<HTMLDivElement>(null);
  const mapRef = useRef<any>(null);
  const markersRef = useRef<Record<string, any>>({});
  const [ready, setReady] = useState(false);
  const [failed, setFailed] = useState(false);
  const [view, setView] = useState<"split" | "map">("split");
  const [q, setQ] = useState("");
  const [cat, setCat] = useState("all");
  const [verifiedOnly, setVerifiedOnly] = useState(false);
  const [selected, setSelected] = useState<string | null>(null);

  const cats = useMemo(() => Array.from(new Set(businesses.map((b) => b.category).filter(Boolean))) as string[], [businesses]);
  const filtered = useMemo(() => businesses.filter((b) =>
    (cat === "all" || b.category === cat) &&
    (!verifiedOnly || b.verified) &&
    (!q || b.name.toLowerCase().includes(q.toLowerCase()) || (b.city ?? "").toLowerCase().includes(q.toLowerCase()))
  ), [businesses, q, cat, verifiedOnly]);

  useEffect(() => {
    let cancelled = false;
    const link = document.createElement("link");
    link.rel = "stylesheet"; link.href = "https://unpkg.com/leaflet@1.9.4/dist/leaflet.css";
    document.head.appendChild(link);
    const s = document.createElement("script");
    s.src = "https://unpkg.com/leaflet@1.9.4/dist/leaflet.js";
    s.onload = () => { if (!cancelled) setReady(true); };
    s.onerror = () => { if (!cancelled) setFailed(true); };
    document.head.appendChild(s);
    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    if (!ready || !mapEl.current || mapRef.current) return;
    const L = (window as any).L;
    const map = L.map(mapEl.current, { scrollWheelZoom: true }).setView([9.08, 7.49], 6);
    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", { attribution: "&copy; OpenStreetMap", maxZoom: 19 }).addTo(map);
    mapRef.current = map;
    return () => { map.remove(); mapRef.current = null; };
  }, [ready]);

  useEffect(() => {
    if (!ready || !mapRef.current) return;
    const L = (window as any).L;
    const map = mapRef.current;
    Object.values(markersRef.current).forEach((m: any) => map.removeLayer(m));
    markersRef.current = {};
    const bounds: [number, number][] = [];
    filtered.forEach((b) => {
      const m = L.circleMarker([b.lat, b.lng], { radius: 8, color: b.verified ? "#7c3aed" : "#2563eb", fillColor: b.verified ? "#7c3aed" : "#2563eb", fillOpacity: 0.85, weight: 2 })
        .addTo(map).bindPopup(`<b>${b.name}</b><br/><a href="/${b.slug}">View profile</a>`);
      m.on("click", () => setSelected(b.id));
      markersRef.current[b.id] = m;
      bounds.push([b.lat, b.lng]);
    });
    if (bounds.length) map.fitBounds(bounds, { padding: [40, 40] });
  }, [ready, filtered]);

  useEffect(() => {
    if (selected && markersRef.current[selected] && mapRef.current) {
      const m = markersRef.current[selected];
      mapRef.current.panTo(m.getLatLng());
      m.openPopup();
    }
  }, [selected]);

  const list = (
    <div className="h-full space-y-2 overflow-y-auto pr-1">
      {filtered.map((b) => (
        <button key={b.id} type="button" onClick={() => setSelected(b.id)}
          className={"block w-full text-left " + (selected === b.id ? "ring-2 ring-primary-600 rounded-xl" : "")}>
          <Card className="p-3 transition-shadow hover:shadow-md">
            <p className="flex items-center gap-1 text-sm font-bold text-navy-900">{b.name}{b.verified && <BadgeCheck className="size-3.5 text-primary-600" />}</p>
            <p className="text-xs text-navy-600">{b.category}{b.city ? " Â· " + b.city : ""}</p>
            <Link href={`/${b.slug}`} className="mt-1 inline-block text-xs font-semibold text-primary-700 hover:underline">View profile</Link>
          </Card>
        </button>
      ))}
      {!filtered.length && <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No businesses match.</p>}
    </div>
  );

  return (
    <div>
      <div className="mb-3 flex flex-wrap items-center gap-2">
        <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name or city" className="h-10 flex-1 rounded-lg border border-line px-3 text-sm" />
        <select value={cat} onChange={(e) => setCat(e.target.value)} className="h-10 rounded-lg border border-line px-2 text-sm">
          <option value="all">All categories</option>
          {cats.map((c) => <option key={c} value={c}>{c}</option>)}
        </select>
        <label className="flex h-10 items-center gap-2 rounded-lg border border-line px-3 text-sm"><input type="checkbox" checked={verifiedOnly} onChange={(e) => setVerifiedOnly(e.target.checked)} /> Verified</label>
        <button type="button" onClick={() => setView(view === "split" ? "map" : "split")} className={buttonClasses("outline", "sm", "lg:hidden")}>
          {view === "split" ? <><MapIcon className="size-4" /> Map</> : <><ListIcon className="size-4" /> List</>}
        </button>
      </div>
      {failed && <p className="mb-3 rounded-lg bg-accent-400/15 p-3 text-xs text-navy-700">Map could not load. Showing list.</p>}
      <div className="grid gap-4 lg:grid-cols-[380px_1fr]" style={{ height: "70vh" }}>
        <div className={(view === "map" ? "hidden" : "") + " lg:block h-full"}>{list}</div>
        <div className={(view === "map" ? "" : "hidden") + " lg:block h-full overflow-hidden rounded-xl border border-line"}>
          <div ref={mapEl} className="h-full w-full" />
        </div>
      </div>
    </div>
  );
}