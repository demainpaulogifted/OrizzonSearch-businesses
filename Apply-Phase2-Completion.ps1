# Apply-Phase2-Completion.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }
function Write-Utf8([string]$p, [string]$c) {
  $d = Split-Path -Parent $p
  if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [System.IO.File]::WriteAllText($p, $c, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $p" -ForegroundColor Green
}
$LF = "`n"

# ---------- migration: privacy-preserving event store ----------
$sql = @'
create table if not exists public.profile_events (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  event_type text not null,
  country text, region text, city text, referrer text,
  created_at timestamptz not null default now()
);
create index if not exists profile_events_business_idx on public.profile_events(business_id);
create index if not exists profile_events_created_idx on public.profile_events(created_at);
alter table public.profile_events enable row level security;
drop policy if exists "profile_events_owner_select" on public.profile_events;
create policy "profile_events_owner_select" on public.profile_events
  for select to authenticated
  using (business_id in (select id from public.businesses where owner_id = auth.uid()));
'@
Write-Utf8 "supabase/migrations/20261224_profile_events.sql" $sql

# ---------- API: track clicks (no raw IP) ----------
$track = @'
import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

const TYPES = new Set(["view", "call", "website", "directions", "whatsapp", "share"]);

export async function POST(req: NextRequest) {
  try {
    const body = await req.json();
    const businessId = String(body.businessId ?? "");
    const type = String(body.type ?? "");
    if (!businessId || !TYPES.has(type)) return NextResponse.json({ ok: false }, { status: 400 });
    const admin = createAdminClient();
    const ref = String(body.referrer ?? req.headers.get("referer") ?? "");
    let refDomain: string | null = null;
    try { refDomain = ref ? new URL(ref).hostname : null; } catch {}
    await admin.from("profile_events").insert({
      business_id: businessId,
      event_type: type,
      country: req.headers.get("x-vercel-ip-country") ?? null,
      region: req.headers.get("x-vercel-ip-country-region") ?? null,
      city: req.headers.get("x-vercel-ip-city") ?? null,
      referrer: refDomain,
    });
    return NextResponse.json({ ok: true });
  } catch {
    return NextResponse.json({ ok: true });
  }
}
'@
Write-Utf8 "src/app/api/track/route.ts" $track

# ---------- client: classify + send click events ----------
$tracker = @'
"use client";
import { useEffect } from "react";

export function ClickTracker({ businessId }: { businessId: string }) {
  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      const a = (e.target as HTMLElement).closest?.("a");
      if (!a) return;
      const href = a.getAttribute("href") ?? "";
      let type: string | null = null;
      if (href.startsWith("tel:")) type = "call";
      else if (href.includes("wa.me")) type = "whatsapp";
      else if (href.includes("google.com/maps")) type = "directions";
      else if (/^https?:\/\//.test(href) && !href.includes(window.location.host)) type = "website";
      if (!type) return;
      fetch("/api/track", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ businessId, type, referrer: document.referrer }),
        keepalive: true,
      }).catch(() => {});
    };
    document.addEventListener("click", onClick);
    return () => document.removeEventListener("click", onClick);
  }, [businessId]);
  return null;
}
'@
Write-Utf8 "src/components/profile/click-tracker.tsx" $tracker

# ---------- client: product card + detail modal ----------
$product = @'
"use client";
import { useState } from "react";
import Image from "next/image";
import { X, MessageCircle, ExternalLink } from "lucide-react";
import { Card, buttonClasses } from "@/components/ui";

export function ProductCard({ p, whatsapp }: { p: any; whatsapp: string | null }) {
  const [open, setOpen] = useState(false);
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  const waHref = wa ? `https://wa.me/${wa}?text=${encodeURIComponent("Hello, I am interested in: " + (p.title ?? ""))}` : null;
  return (
    <>
      <Card className="overflow-hidden">
        <button type="button" onClick={() => setOpen(true)} className="block w-full text-left">
          {p.image_url && (
            <div className="relative h-24">
              <Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
            </div>
          )}
          <div className="p-3">
            <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
            {typeof p.price === "number" && p.price > 0 && (
              <p className="mt-0.5 text-xs font-semibold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>
            )}
            {p.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{p.description}</p>}
          </div>
        </button>
        <div className="px-3 pb-3">
          <button type="button" onClick={() => setOpen(true)} className={buttonClasses("primary", "sm", "w-full")}>View details</button>
        </div>
      </Card>

      {open && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-navy-950/60 p-0 sm:items-center sm:p-4" onClick={() => setOpen(false)}>
          <div className="max-h-[90vh] w-full max-w-lg overflow-y-auto rounded-t-2xl bg-white sm:rounded-2xl" onClick={(e) => e.stopPropagation()}>
            <div className="relative h-56 bg-navy-900">
              {p.image_url && <Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="100vw" />}
              <button type="button" onClick={() => setOpen(false)} aria-label="Close" className="absolute right-3 top-3 flex size-9 items-center justify-center rounded-full bg-white/90 text-navy-900"><X className="size-4" /></button>
            </div>
            <div className="p-5">
              <h3 className="text-lg font-extrabold text-navy-900">{p.title}</h3>
              {typeof p.price === "number" && p.price > 0 && (
                <p className="mt-1 text-base font-bold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>
              )}
              {p.description && <p className="mt-3 whitespace-pre-line text-sm leading-6 text-navy-700">{p.description}</p>}
              <div className="mt-5 flex flex-wrap gap-2">
                {waHref && <a href={waHref} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "md", "flex-1")}><MessageCircle className="size-4" /> Order on WhatsApp</a>}
                {p.external_link && <a href={p.external_link} target="_blank" rel="noopener noreferrer" className={buttonClasses("outline", "md", "flex-1")}><ExternalLink className="size-4" /> Inquire</a>}
              </div>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
'@
Write-Utf8 "src/components/profile/product-card.tsx" $product

# ---------- server: events block (tolerant) ----------
$events = @'
import { CalendarDays } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function EventsBlock({ businessId }: { businessId: string }) {
  const supabase = await createClient();
  const { data, error } = await supabase.from("events").select("*").eq("business_id", businessId).limit(5);
  if (error || !data || !data.length) return null;
  return (
    <section aria-label="Events">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">Events &amp; Promotions</h2>
      <div className="space-y-2">
        {(data as any[]).map((e, i) => {
          const title = e.title ?? e.name ?? "Event";
          const when = e.starts_at ?? e.start_date ?? e.date ?? null;
          return (
            <Card key={e.id ?? i} className="flex items-start gap-3 p-4">
              <CalendarDays className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{title}</p>
                {when && <p className="mt-0.5 text-xs text-navy-500">{new Date(when).toLocaleDateString()}</p>}
                {e.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{e.description}</p>}
              </div>
            </Card>
          );
        })}
      </div>
    </section>
  );
}
'@
Write-Utf8 "src/components/profile/events-block.tsx" $events

# ---------- server: other locations ----------
$locs = @'
import Link from "next/link";
import { MapPin } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function LocationsBlock({ businessId, primaryId }: { businessId: string; primaryId: string | null }) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_locations").select("id,name,city,state_region,address_line1,is_primary")
    .eq("business_id", businessId);
  if (error || !data) return null;
  const others = (data as any[]).filter((l) => l.id !== primaryId && !l.is_primary);
  if (!others.length) return null;
  return (
    <section aria-label="More locations">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">More locations</h2>
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
        {others.map((l) => (
          <Link key={l.id} href={`/location/${l.id}`}>
            <Card className="flex items-start gap-2 p-3 transition-shadow hover:shadow-md">
              <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name ?? l.city}</p>
                <p className="text-xs text-navy-600">{[l.address_line1, l.city, l.state_region].filter(Boolean).join(", ")}</p>
              </div>
            </Card>
          </Link>
        ))}
      </div>
    </section>
  );
}
'@
Write-Utf8 "src/components/profile/locations-block.tsx" $locs

# ---------- public: single location permalink ----------
$locPage = @'
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { MapPin, ArrowLeft } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, buttonClasses } from "@/components/ui";

export async function generateMetadata({ params }: { params: Promise<{ id: string }> }): Promise<Metadata> {
  const { id } = await params;
  const supabase = await createClient();
  const { data } = await supabase.from("business_locations").select("name,city,business:businesses(name)").eq("id", id).maybeSingle();
  if (!data) return { title: "Location not found" };
  return { title: `${(data as any).name ?? (data as any).city} - ${(data as any).business?.name ?? ""}` };
}

export default async function LocationPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const supabase = await createClient();
  const { data: loc } = await supabase
    .from("business_locations")
    .select("id,name,address_line1,city,state_region,country_code,postal_code,latitude,longitude,business:businesses(id,name,slug)")
    .eq("id", id).maybeSingle();
  if (!loc) notFound();
  const l = loc as any;
  const b = l.business;
  const address = [l.address_line1, l.city, l.state_region, l.country_code].filter(Boolean).join(", ");
  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      {b && <Link href={`/${b.slug}`} className="inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"><ArrowLeft className="size-3" /> {b.name}</Link>}
      <h1 className="mt-2 text-2xl font-extrabold text-navy-900">{l.name ?? l.city}</h1>
      <p className="mt-1 flex items-start gap-2 text-sm text-navy-600"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}</p>
      {l.latitude != null && l.longitude != null && (
        <Card className="mt-4 overflow-hidden">
          <div className="h-72">
            <iframe title={`Map of ${l.name ?? l.city}`} width="100%" height="100%" style={{ border: 0 }} loading="lazy"
              src={`https://www.openstreetmap.org/export/embed.html?bbox=${l.longitude - 0.01},${l.latitude - 0.01},${l.longitude + 0.01},${l.latitude + 0.01}&layer=mapnik&marker=${l.latitude},${l.longitude}`} />
          </div>
          <div className="p-3">
            <a href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm")}>Get directions</a>
          </div>
        </Card>
      )}
    </div>
  );
}
'@
Write-Utf8 "src/app/(public)/location/[id]/page.tsx" $locPage

# ---------- client: discovery map (Leaflet CDN, graceful fallback) ----------
$mapClient = @'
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
            <p className="text-xs text-navy-600">{b.category}{b.city ? " · " + b.city : ""}</p>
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
'@
Write-Utf8 "src/components/map/discover-map.tsx" $mapClient

# ---------- public: /map discovery page ----------
$mapPage = @'
import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { DiscoverMap } from "@/components/map/discover-map";

export const metadata: Metadata = { title: "Discover businesses on the map" };

export default async function MapPage() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select("id,name,slug,verification_status,category:business_categories(name),primary_location:business_locations!inner(latitude,longitude,city)")
    .eq("publication_status", "published").eq("moderation_status", "approved")
    .eq("primary_location.is_primary", true).limit(200);
  const businesses = ((data ?? []) as any[])
    .filter((b) => b.primary_location?.[0]?.latitude != null)
    .map((b) => ({
      id: b.id, name: b.name, slug: b.slug,
      lat: b.primary_location[0].latitude, lng: b.primary_location[0].longitude,
      city: b.primary_location[0].city ?? null,
      category: b.category?.name ?? null,
      verified: b.verification_status === "verified",
    }));
  return (
    <div className="mx-auto max-w-7xl px-4 py-6 lg:px-6">
      <h1 className="text-xl font-extrabold text-navy-900">Discover on the map</h1>
      <p className="mb-4 text-sm text-navy-600">Select a business to focus its marker.</p>
      <DiscoverMap businesses={businesses} />
    </div>
  );
}
'@
Write-Utf8 "src/app/(public)/map/page.tsx" $mapPage

# ---------- owner dashboard: real overview ----------
$dash = @'
import Link from "next/link";
import { redirect } from "next/navigation";
import { Eye, MousePointerClick, Store, Star, Plus, Map as MapIcon, BadgeCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { Card, buttonClasses, Badge, SectionHeader } from "@/components/ui";

export default async function DashboardOverview() {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard");
  const supabase = await createClient();

  const { data: biz } = await supabase
    .from("businesses").select("id,name,slug,claim_status,verification_status,publication_status,moderation_status,created_at")
    .eq("owner_id", user.id).order("created_at", { ascending: false });
  const businesses = (biz ?? []) as any[];
  const ids = businesses.map((b) => b.id);

  let views = 0, clicks = 0;
  if (ids.length) {
    const { data: ev } = await supabase.from("profile_events").select("event_type").in("business_id", ids);
    for (const e of (ev ?? []) as any[]) { if (e.event_type === "view") views++; else clicks++; }
  }
  const { data: rev } = ids.length
    ? await supabase.from("reviews").select("id,rating,title,body,created_at,business:businesses(name)").in("business_id", ids).eq("moderation_status", "approved").order("created_at", { ascending: false }).limit(5)
    : { data: [] as any[] };
  const reviews = (rev ?? []) as any[];

  const stats = [
    { label: "Profile views", value: views, icon: Eye },
    { label: "Action clicks", value: clicks, icon: MousePointerClick },
    { label: "Listings", value: businesses.length, icon: Store },
    { label: "Reviews", value: reviews.length, icon: Star },
  ];

  return (
    <div className="mx-auto max-w-6xl px-4 py-8">
      <SectionHeader title="Workspace Overview" subtitle="Your listings, performance and quick actions." />
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {stats.map((s) => (
          <Card key={s.label} className="p-4">
            <s.icon className="size-4 text-primary-600" />
            <p className="mt-2 text-2xl font-extrabold tabular-nums text-navy-900">{s.value}</p>
            <p className="text-xs text-navy-600">{s.label}</p>
          </Card>
        ))}
      </div>

      <div className="mt-6 flex flex-wrap gap-2">
        <Link href="/dashboard/businesses" className={buttonClasses("primary", "md")}><Plus className="size-4" /> Manage businesses</Link>
        <Link href="/map" className={buttonClasses("outline", "md")}><MapIcon className="size-4" /> Explore map</Link>
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">Your listings</h2>
      {!businesses.length && (
        <Card className="p-6 text-sm text-navy-600">You have no listings yet. <Link href="/dashboard/businesses" className="font-semibold text-primary-700 underline">Add your first business</Link>.</Card>
      )}
      <div className="space-y-2">
        {businesses.map((b) => (
          <Card key={b.id} className="flex flex-wrap items-center justify-between gap-2 p-4">
            <div>
              <p className="text-sm font-bold text-navy-900">{b.name}</p>
              <div className="mt-1 flex flex-wrap gap-1">
                <Badge tone={b.publication_status === "published" ? "success" : "neutral"}>{b.publication_status}</Badge>
                <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>{b.moderation_status}</Badge>
                {b.claim_status === "claimed" && <Badge tone="primary"><BadgeCheck className="size-3" /> claimed</Badge>}
              </div>
            </div>
            <div className="flex gap-2">
              <Link href={`/${b.slug}`} className={buttonClasses("outline", "sm")}>View public</Link>
              <Link href="/dashboard/businesses" className={buttonClasses("outlinePrimary", "sm")}>Edit</Link>
            </div>
          </Card>
        ))}
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">Recent reviews</h2>
      {!reviews.length && <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No reviews yet.</p>}
      <div className="space-y-2">
        {reviews.map((r) => (
          <Card key={r.id} className="p-4">
            <p className="text-xs font-semibold text-navy-500">{r.business?.name}</p>
            <p className="mt-1 text-sm font-bold text-navy-900">{r.title ?? "Review"} - {r.rating}/5</p>
            <p className="mt-1 line-clamp-2 text-sm text-navy-700">{r.body}</p>
          </Card>
        ))}
      </div>
    </div>
  );
}
'@
Write-Utf8 "src/app/(dashboard)/dashboard/page.tsx" $dash

# ---------- patch profile page (LF-normalized, idempotent) ----------
$pagePath = "src/app/(public)/[slug]/page.tsx"
$page = [System.IO.File]::ReadAllText($pagePath).Replace("`r`n", "`n")
if ($page.Contains("ClickTracker")) {
  Write-Host "  page.tsx already patched" -ForegroundColor Yellow
} else {
  $imp = 'import { SimilarBusinesses } from "@/components/profile/similar-businesses";'
  $page = $page.Replace($imp, $imp + $LF + 'import { ProductCard } from "@/components/profile/product-card";' + $LF + 'import { ClickTracker } from "@/components/profile/click-tracker";' + $LF + 'import { EventsBlock } from "@/components/profile/events-block";' + $LF + 'import { LocationsBlock } from "@/components/profile/locations-block";' + $LF + 'import { createAdminClient } from "@/lib/supabase/admin";' + $LF + 'import { headers } from "next/headers";')

  $viewAnchor = '  if (!previewMode) {' + $LF + '    await recordEvent({ businessId: b.id, eventType: "view", request: { ip: null, userAgent: null }, referrer: null });' + $LF + '  }'
  $viewAdd = $viewAnchor + $LF + '  try {' + $LF + '    const h = await headers();' + $LF + '    const admin = createAdminClient();' + $LF + '    let refDomain: string | null = null;' + $LF + '    try { const r = h.get("referer"); refDomain = r ? new URL(r).hostname : null; } catch {}' + $LF + '    await admin.from("profile_events").insert({ business_id: b.id, event_type: "view", country: h.get("x-vercel-ip-country"), region: h.get("x-vercel-ip-country-region"), city: h.get("x-vercel-ip-city"), referrer: refDomain });' + $LF + '  } catch {}'
  $page = $page.Replace($viewAnchor, $viewAdd)

  $page = $page.Replace('<MarkSeen slug={b.slug} />', '<MarkSeen slug={b.slug} />' + $LF + '      <ClickTracker businessId={b.id} />')

  $pa = '<ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />'
  $wa = $pa + $LF + '            {whatsapp && (<a href={`https://wa.me/${whatsapp.replace(/\D/g, "")}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "mt-2")}>WhatsApp</a>)}'
  $page = $page.Replace($pa, $wa)

  $prodOld = '                {(products ?? []).map((p: any) => (' + $LF + '                  <Card key={p.id} className="overflow-hidden">'
  $prodNew = '                {(products ?? []).map((p: any) => (<ProductCard key={p.id} p={p} whatsapp={whatsapp} />))}' + $LF + '                {false && (<Card className="overflow-hidden">'
  $page = $page.Replace($prodOld, $prodNew)

  $sim = '          <SimilarBusinesses businessId={b.id} categorySlug={(b.category as any)?.slug ?? null} categoryName={(b.category as any)?.name ?? null} />'
  $page = $page.Replace($sim, '          <EventsBlock businessId={b.id} />' + $LF + '          <LocationsBlock businessId={b.id} primaryId={loc?.id ?? null} />' + $LF + $sim)

  $aside = '        <aside className="hidden space-y-4 lg:block" aria-label="Business sidebar">'
  $page = $page.Replace($aside, $aside + $LF + '          <Card className="p-4"><Link href="/map" className={buttonClasses("outline", "sm", "w-full")}>Explore businesses on the map</Link></Card>')

  Write-Utf8 $pagePath $page
}

Write-Host "`nDONE. Run the SQL, then: npx tsc --noEmit ; git add -A ; git commit -m 'feat(phase2): dashboard, modal, events, locations, map, analytics' ; git push origin main" -ForegroundColor Cyan