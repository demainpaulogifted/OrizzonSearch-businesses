# Apply-WorldwideLocations.ps1
# OrizzonSearch - Worldwide locations upgrade (countries, regions/cities, autocomplete,
# map pin picker, branch maps, postal-aware addresses, empty-coords bug fix).
# Run from the repo root:  powershell -ExecutionPolicy Bypass -File .\Apply-WorldwideLocations.ps1

$ErrorActionPreference = "Continue"
$PSNativeCommandUseErrorActionPreference = $false
$root = (Get-Location).Path

if (!(Test-Path -LiteralPath (Join-Path $root "package.json"))) {
  Write-Host "ERROR: run this script from the repo root (package.json not found)." -ForegroundColor Red
  exit 1
}

$script:Warns = @()
function Norm([string]$s) { return $s -replace "`r`n", "`n" }
function Read-Repo([string]$rel) { return [System.IO.File]::ReadAllText((Join-Path $root $rel)) }
function Save-Repo([string]$rel, [string]$content) {
  $full = Join-Path $root $rel
  $dir = Split-Path $full -Parent
  if (!(Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($full, $content, [System.Text.UTF8Encoding]::new($false))
}
function Write-New([string]$rel, [string]$content) {
  Save-Repo $rel (Norm $content)
  Write-Host "  created  $rel" -ForegroundColor Green
}
function Patch-Text([string]$rel, [string]$old, [string]$new, [string]$label) {
  $c = Read-Repo $rel; $old = Norm $old; $new = Norm $new
  if ($c.Contains($new)) { Write-Host "  already: $label" -ForegroundColor DarkGray; return }
  if (!$c.Contains($old)) { $script:Warns += "$rel :: $label"; Write-Host "  WARNING anchor missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($c.Replace($old, $new))
  Write-Host "  patched  $label" -ForegroundColor Green
}
function Patch-Regex([string]$rel, [string]$pattern, [string]$new, [string]$label, [string]$done) {
  $c = Read-Repo $rel; $new = Norm $new
  if ($done -and $c.Contains($done)) { Write-Host "  already: $label" -ForegroundColor DarkGray; return }
  $rx = [regex]::new($pattern)
  if (!$rx.IsMatch($c)) { $script:Warns += "$rel :: $label"; Write-Host "  WARNING anchor missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($rx.Replace($c, $new, 1))
  Write-Host "  patched  $label" -ForegroundColor Green
}
function Patch-Slice([string]$rel, [string]$start, [string]$end, [string]$new, [string]$label, [string]$done) {
  $c = Read-Repo $rel; $new = Norm $new
  if ($done -and $c.Contains($done)) { Write-Host "  already: $label" -ForegroundColor DarkGray; return }
  $i = $c.IndexOf($start)
  if ($i -lt 0) { $script:Warns += "$rel :: $label (start)"; Write-Host "  WARNING start missing: $label" -ForegroundColor Yellow; return }
  $j = $c.IndexOf($end, $i + $start.Length)
  if ($j -lt 0) { $script:Warns += "$rel :: $label (end)"; Write-Host "  WARNING end missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($c.Substring(0, $i) + $new + $c.Substring($j))
  Write-Host "  patched  $label" -ForegroundColor Green
}
function Patch-Through([string]$rel, [string]$start, [string]$end, [string]$new, [string]$label, [string]$done) {
  $c = Read-Repo $rel; $new = Norm $new
  if ($done -and $c.Contains($done)) { Write-Host "  already: $label" -ForegroundColor DarkGray; return }
  $i = $c.IndexOf($start)
  if ($i -lt 0) { $script:Warns += "$rel :: $label (start)"; Write-Host "  WARNING start missing: $label" -ForegroundColor Yellow; return }
  $j = $c.IndexOf($end, $i + $start.Length)
  if ($j -lt 0) { $script:Warns += "$rel :: $label (end)"; Write-Host "  WARNING end missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($c.Substring(0, $i) + $new + $c.Substring($j + $end.Length))
  Write-Host "  patched  $label" -ForegroundColor Green
}

Write-Host "== 1/5 Git branch ==" -ForegroundColor Cyan
$branchExists = git branch --list feat/worldwide-locations
if ($branchExists) { git checkout feat/worldwide-locations } else { git checkout -b feat/worldwide-locations }

Write-Host "== 2/5 Install dataset package ==" -ForegroundColor Cyan
npm install country-state-city
if ($LASTEXITCODE -ne 0) { Write-Host "WARNING: npm install failed - run it manually." -ForegroundColor Yellow }

Write-Host "== 3/5 New files ==" -ForegroundColor Cyan

$sql = @'
-- Worldwide location infrastructure. Extends existing tables; no breaking changes.

-- 1) Fix mojibake currency symbols from the original seed
update public.currencies set symbol = '₦' where code = 'NGN';
update public.currencies set symbol = '₵' where code = 'GHS';
update public.currencies set symbol = '£' where code = 'GBP';
update public.currencies set symbol = '€' where code = 'EUR';

-- 2) Country centroids (used to bias address search toward the selected country)
alter table public.countries
  add column if not exists center_lat double precision,
  add column if not exists center_lng double precision;

-- 3) Location metadata on every branch
alter table public.business_locations
  add column if not exists district text,
  add column if not exists formatted_address text,
  add column if not exists place_id text,
  add column if not exists location_source text not null default 'manual',
  add column if not exists location_accuracy text,
  add column if not exists location_verified_at timestamptz;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_source_chk
    check (location_source in ('manual','osm','google','device','import'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_accuracy_chk
    check (location_accuracy is null or location_accuracy in
      ('rooftop','building','street','locality','approximate'));
exception when duplicate_object then null; end $$;

-- 4) Coordinates must come in pairs. Clean legacy half-pairs first.
update public.business_locations set longitude = null where latitude is null and longitude is not null;
update public.business_locations set latitude  = null where longitude is null and latitude is not null;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_coords_pair
    check ((latitude is null) = (longitude is null));
exception when duplicate_object then null; end $$;

-- 5) Lookup indexes
create index if not exists business_locations_region_idx
  on public.business_locations(country_code, state_region, city);
create index if not exists business_locations_coords_idx
  on public.business_locations(latitude, longitude) where latitude is not null;
create index if not exists business_locations_place_idx
  on public.business_locations(place_id) where place_id is not null;

-- 6) Which countries can complete a paid listing right now.
--    View runs with owner rights: it exposes only public flags, never fee/gateway config.
create or replace view public.country_listing_status as
select
  c.code, c.name, c.phone_code, c.center_lat, c.center_lng,
  (
    c.business_plans_enabled and exists (
      select 1
      from public.listing_fee_prices f
      where f.country_code = c.code
        and f.is_active and f.amount > 0
        and exists (select 1 from public.flutterwave_country_currencies fc
                    where fc.country_code = c.code and fc.currency_code = f.currency_code)
        and exists (select 1 from public.payment_gateways g
                    where g.provider = 'flutterwave' and g.country_code = c.code and g.is_enabled)
    )
  ) as listings_enabled
from public.countries c
where c.is_active;

grant select on public.country_listing_status to anon, authenticated;
'@
Write-New "supabase/migrations/20261225000001_worldwide_locations.sql" $sql

$seed = @'
// Usage: node scripts/seed-world-countries.mjs   (safe to re-run)
import { readFileSync } from "node:fs";
import { createClient } from "@supabase/supabase-js";

function loadEnv(path) {
  try {
    const env = {};
    for (const line of readFileSync(path, "utf8").split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z0-9_]+)\s*=\s*(.*)\s*$/);
      if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, "");
    }
    return env;
  } catch { return {}; }
}

const env = { ...loadEnv(".env.local"), ...process.env };
const url = env.NEXT_PUBLIC_SUPABASE_URL;
const key = env.SUPABASE_SERVICE_ROLE_KEY || env.SUPABASE_SECRET_KEY;
if (!url || !key) {
  console.error("Missing NEXT_PUBLIC_SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY in .env.local");
  process.exit(1);
}

const ZERO_DEC = new Set(["BIF","CLP","DJF","GNF","ISK","JPY","KMF","KRW","PYG","RWF","UGX","VND","VUV","XAF","XOF","XPF"]);
const THREE_DEC = new Set(["BHD","IQD","JOD","KWD","LYD","OMR","TND"]);

const res = await fetch("https://raw.githubusercontent.com/mledoze/countries/master/countries.json");
if (!res.ok) { console.error("Dataset download failed:", res.status); process.exit(1); }
const countries = await res.json();

const currencies = new Map();
const rows = [];
for (const c of countries) {
  if (!c.cca2) continue;
  const codes = Object.keys(c.currencies ?? {});
  for (const code of codes) {
    if (!currencies.has(code)) {
      const meta = c.currencies[code];
      currencies.set(code, {
        code, name: meta?.name || code, symbol: meta?.symbol || code,
        decimals: ZERO_DEC.has(code) ? 0 : THREE_DEC.has(code) ? 3 : 2,
      });
    }
  }
  const phone = c.idd?.root ? `${c.idd.root}${(c.idd.suffixes ?? [""])[0] ?? ""}` : null;
  rows.push({
    code: c.cca2,
    name: c.name?.common ?? c.cca2,
    currency_code: codes[0] ?? "USD",
    phone_code: phone && phone.length <= 8 ? phone : (c.idd?.root ?? null),
    center_lat: c.latlng?.[0] ?? null,
    center_lng: c.latlng?.[1] ?? null,
    business_plans_enabled: false,
    is_active: true,
  });
}
if (!currencies.has("USD")) currencies.set("USD", { code: "USD", name: "US Dollar", symbol: "$", decimals: 2 });

const supabase = createClient(url, key, { auth: { persistSession: false } });

let r = await supabase.from("currencies").upsert([...currencies.values()], { onConflict: "code", ignoreDuplicates: true });
if (r.error) { console.error("currencies:", r.error.message); process.exit(1); }

r = await supabase.from("countries").upsert(rows, { onConflict: "code", ignoreDuplicates: true });
if (r.error) { console.error("countries:", r.error.message); process.exit(1); }

// Backfill centroids on rows that already existed (static reference data, safe to refresh)
r = await supabase.from("countries").upsert(
  rows.map(({ code, center_lat, center_lng }) => ({ code, center_lat, center_lng })),
  { onConflict: "code" }
);
if (r.error) { console.error("centroids:", r.error.message); process.exit(1); }

const { count } = await supabase.from("countries").select("*", { count: "exact", head: true });
console.log(`Done. Processed ${rows.length} countries / ${currencies.size} currencies. countries table now has ${count} rows.`);
console.log("New countries are location-selectable; paid listings stay disabled until fees + Flutterwave are configured for them.");
'@
Write-New "scripts/seed-world-countries.mjs" $seed

$geoTypes = @'
export type LocationAccuracy = "rooftop" | "building" | "street" | "locality" | "approximate";

export type AddressSuggestion = {
  placeId: string;            // e.g. "osm:W704991085" - keep separate from your own IDs
  source: "osm";
  label: string;              // full human-readable address
  name: string | null;
  addressLine1: string | null;
  district: string | null;
  city: string | null;
  stateRegion: string | null;
  countryCode: string | null; // ISO 3166-1 alpha-2
  postalCode: string | null;
  lat: number;
  lng: number;
  accuracy: LocationAccuracy;
};
'@
Write-New "src/lib/geo/types.ts" $geoTypes

$photon = @'
import "server-only";
import type { AddressSuggestion, LocationAccuracy } from "./types";

const PHOTON = "https://photon.komoot.io";
const HEADERS = { "User-Agent": "OrizzonSearch/1.0 (worldwide business directory; https://orizzonsearch.com)" };

type PhotonFeature = { geometry: { coordinates: [number, number] }; properties: Record<string, any> };

// Best-effort per-instance rate limit (fair use of the public geocoder).
const hits = new Map<string, { window: number; count: number }>();
export function rateLimited(ip: string, max = 40): boolean {
  const now = Date.now();
  const h = hits.get(ip);
  if (!h || now - h.window > 60_000) { hits.set(ip, { window: now, count: 1 }); return false; }
  h.count += 1;
  return h.count > max;
}

function accuracyOf(p: Record<string, any>): LocationAccuracy {
  if (p.osm_key === "place" && p.osm_value === "house") return "rooftop";
  if (p.type === "house" || p.osm_key === "building") return "building";
  if (p.osm_key === "highway") return "street";
  if (p.osm_key === "place") return "locality";
  return "approximate";
}

function toSuggestion(f: PhotonFeature): AddressSuggestion | null {
  const p = f.properties ?? {};
  const [lng, lat] = f.geometry?.coordinates ?? [];
  if (typeof lat !== "number" || typeof lng !== "number") return null;
  const street = [p.street, p.housenumber].filter(Boolean).join(" ").trim() || null;
  const city = p.city ?? p.town ?? p.village ?? p.county ?? null;
  const label = [p.name, street, p.district, city, p.state, p.postcode, p.country]
    .filter(Boolean)
    .filter((v: string, i: number, a: string[]) => a.indexOf(v) === i)
    .join(", ");
  return {
    placeId: `osm:${p.osm_type ?? "N"}${p.osm_id ?? ""}`,
    source: "osm",
    label,
    name: p.name ?? null,
    addressLine1: street ?? (p.osm_key !== "place" ? p.name ?? null : null),
    district: p.district ?? p.suburb ?? null,
    city,
    stateRegion: p.state ?? null,
    countryCode: typeof p.countrycode === "string" ? p.countrycode.toUpperCase() : null,
    postalCode: p.postcode ?? null,
    lat,
    lng,
    accuracy: accuracyOf(p),
  };
}

async function photonGet(path: string): Promise<PhotonFeature[]> {
  const res = await fetch(`${PHOTON}${path}`, {
    headers: HEADERS,
    signal: AbortSignal.timeout(6500),
    cache: "no-store",
  });
  if (!res.ok) throw new Error(`Geocoder HTTP ${res.status}`);
  const json = await res.json();
  return Array.isArray(json?.features) ? json.features : [];
}

export async function searchAddresses(q: string, bias?: { lat: number | null; lng: number | null }): Promise<AddressSuggestion[]> {
  const params = new URLSearchParams({ q, limit: "8", lang: "en" });
  if (bias?.lat != null && bias?.lng != null) {
    params.set("lat", String(bias.lat));
    params.set("lon", String(bias.lng));
  }
  const features = await photonGet(`/api?${params}`);
  return features.map(toSuggestion).filter((s): s is AddressSuggestion => s !== null);
}

export async function reverseGeocode(lat: number, lng: number): Promise<AddressSuggestion | null> {
  const features = await photonGet(`/reverse?lat=${lat}&lon=${lng}&lang=en`);
  return features.length ? toSuggestion(features[0]) : null;
}
'@
Write-New "src/lib/geo/photon.ts" $photon

$routeSearch = @'
import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { searchAddresses, rateLimited } from "@/lib/geo/photon";

export async function GET(req: NextRequest) {
  const q = (req.nextUrl.searchParams.get("q") ?? "").trim();
  const country = (req.nextUrl.searchParams.get("country") ?? "").trim().toUpperCase();
  if (q.length < 3 || q.length > 120) return NextResponse.json({ results: [] });
  if (country && !/^[A-Z]{2}$/.test(country)) return NextResponse.json({ results: [] });

  const ip = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "local";
  if (rateLimited(ip)) return NextResponse.json({ results: [], error: "rate_limited" }, { status: 429 });

  try {
    let query = q;
    let bias: { lat: number | null; lng: number | null } | undefined;
    if (country) {
      const supabase = await createClient();
      const { data } = await supabase.from("countries").select("name,center_lat,center_lng").eq("code", country).maybeSingle();
      if (data) {
        query = `${q}, ${data.name}`;
        bias = { lat: data.center_lat, lng: data.center_lng };
      }
    }
    let results = await searchAddresses(query, bias);
    if (country) results = results.filter((r) => r.countryCode === country);
    return NextResponse.json({ results }, {
      headers: { "Cache-Control": "public, max-age=0, s-maxage=86400, stale-while-revalidate=604800" },
    });
  } catch {
    return NextResponse.json({ results: [], error: "geocoder_unavailable" }, { status: 502 });
  }
}
'@
Write-New "src/app/api/geo/search/route.ts" $routeSearch

$routeReverse = @'
import { NextRequest, NextResponse } from "next/server";
import { reverseGeocode, rateLimited } from "@/lib/geo/photon";

export async function GET(req: NextRequest) {
  const latRaw = req.nextUrl.searchParams.get("lat");
  const lngRaw = req.nextUrl.searchParams.get("lng");
  if (latRaw == null || lngRaw == null) return NextResponse.json({ result: null }, { status: 400 });
  const lat = Number(latRaw);
  const lng = Number(lngRaw);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || lat < -90 || lat > 90 || lng < -180 || lng > 180)
    return NextResponse.json({ result: null }, { status: 400 });

  const ip = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "local";
  if (rateLimited(ip)) return NextResponse.json({ result: null, error: "rate_limited" }, { status: 429 });

  try {
    const result = await reverseGeocode(lat, lng);
    return NextResponse.json({ result }, {
      headers: { "Cache-Control": "public, max-age=0, s-maxage=86400, stale-while-revalidate=604800" },
    });
  } catch {
    return NextResponse.json({ result: null, error: "geocoder_unavailable" }, { status: 502 });
  }
}
'@
Write-New "src/app/api/geo/reverse/route.ts" $routeReverse

$routeRegions = @'
import { NextRequest, NextResponse } from "next/server";
import { State } from "country-state-city";

export async function GET(req: NextRequest) {
  const country = (req.nextUrl.searchParams.get("country") ?? "").toUpperCase();
  if (!/^[A-Z]{2}$/.test(country)) return NextResponse.json({ regions: [] }, { status: 400 });
  const regions = State.getStatesOfCountry(country).map((s) => ({ code: s.isoCode, name: s.name }));
  return NextResponse.json({ regions }, {
    headers: { "Cache-Control": "public, max-age=86400, s-maxage=604800, stale-while-revalidate=604800" },
  });
}
'@
Write-New "src/app/api/geo/regions/route.ts" $routeRegions

$routeCities = @'
import { NextRequest, NextResponse } from "next/server";
import { City } from "country-state-city";

export async function GET(req: NextRequest) {
  const country = (req.nextUrl.searchParams.get("country") ?? "").toUpperCase();
  const state = (req.nextUrl.searchParams.get("state") ?? "").trim();
  if (!/^[A-Z]{2}$/.test(country) || !state || state.length > 10)
    return NextResponse.json({ cities: [] }, { status: 400 });
  const cities = City.getCitiesOfState(country, state).map((c) => ({ name: c.name }));
  return NextResponse.json({ cities }, {
    headers: { "Cache-Control": "public, max-age=86400, s-maxage=604800, stale-while-revalidate=604800" },
  });
}
'@
Write-New "src/app/api/geo/cities/route.ts" $routeCities

$leafletMap = @'
"use client";

import { useEffect, useMemo, useState } from "react";
import { MapContainer, Marker, Popup, TileLayer, useMap } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import type { MapPoint } from "./business-map";

// Override with your own provider as traffic grows (MapTiler, Geoapify, Thunderforest...).
export const MAP_TILE_URL =
  process.env.NEXT_PUBLIC_MAP_TILE_URL ??
  "https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png";
export const MAP_TILE_ATTRIBUTION =
  process.env.NEXT_PUBLIC_MAP_ATTRIBUTION ??
  '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors &copy; <a href="https://carto.com/attributions">CARTO</a>';

const icon = (color: string) =>
  L.divIcon({
    className: "",
    html: `<div style="width:28px;height:28px;border-radius:50% 50% 50% 4px;background:${color};border:3px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,0.3);transform:rotate(-45deg);"></div>`,
    iconSize: [28, 28],
    iconAnchor: [14, 28],
  });

function Focuser({ focus, points }: { focus?: string | null; points: MapPoint[] }) {
  const map = useMap();
  useEffect(() => {
    if (!focus) return;
    const p = points.find((x) => x.id === focus || x.slug === focus);
    if (p) map.flyTo([p.lat, p.lng], 15, { duration: 0.6 });
  }, [focus, points, map]);
  return null;
}

function FitBounds({ points }: { points: MapPoint[] }) {
  const map = useMap();
  useEffect(() => {
    if (points.length < 2) return;
    const bounds = L.latLngBounds(points.map((p) => [p.lat, p.lng] as [number, number]));
    map.fitBounds(bounds, { padding: [40, 40], maxZoom: 15 });
  }, [points, map]);
  return null;
}

export default function LeafletMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);

  const center: [number, number] = useMemo(() => {
    if (points.length === 0) return [20, 0]; // world view
    return [points[0].lat, points[0].lng];
  }, [points]);

  if (!mounted) return <div className={className} />;

  return (
    <MapContainer
      center={center}
      zoom={points.length === 1 ? 16 : points.length ? 12 : 2}
      className={className ?? "h-full w-full"}
      scrollWheelZoom
      worldCopyJump
    >
      <TileLayer attribution={MAP_TILE_ATTRIBUTION} url={MAP_TILE_URL} maxZoom={19} />
      {points.map((p) => (
        <Marker
          key={p.id}
          position={[p.lat, p.lng]}
          icon={icon(p.sponsored ? "#7c3aed" : p.verified ? "#2563eb" : "#64748b")}
          eventHandlers={{ click: () => onSelect?.(p.slug) }}
        >
          <Popup>
            {p.slug ? (
              <a href={p.href ?? `/${p.slug}`} className="font-semibold text-primary-700">{p.name}</a>
            ) : (
              <span className="font-semibold">{p.name}</span>
            )}
            {p.address && <div className="mt-0.5 max-w-[220px] text-xs">{p.address}</div>}
          </Popup>
        </Marker>
      ))}
      <FitBounds points={points} />
      <Focuser focus={focus} points={points} />
    </MapContainer>
  );
}
'@
Write-New "src/components/map/leaflet-map.tsx" $leafletMap

$businessMap = @'
"use client";

import dynamic from "next/dynamic";
import { MapPin } from "lucide-react";

type MapPoint = {
  id: string;
  name: string;
  slug: string;
  lat: number;
  lng: number;
  verified?: boolean;
  sponsored?: boolean;
  address?: string | null;
  href?: string; // overrides the default /{slug} popup link (used for /location/{id})
};

const LeafletMap = dynamic(() => import("./leaflet-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-full place-items-center bg-soft">
      <MapPin className="size-6 text-primary-600" />
      <p className="mt-2 text-xs text-navy-600">Loading map...</p>
    </div>
  ),
});

export function BusinessMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  return (
    <LeafletMap points={points} focus={focus} onSelect={onSelect} className={className} />
  );
}

export type { MapPoint };
'@
Write-New "src/components/map/business-map.tsx" $businessMap

$pickerMap = @'
"use client";

import { useEffect, useRef, useState } from "react";
import { MapContainer, Marker, TileLayer, useMap, useMapEvents } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import { LocateFixed, Loader2 } from "lucide-react";
import { MAP_TILE_URL, MAP_TILE_ATTRIBUTION } from "./leaflet-map";

const pin = L.divIcon({
  className: "",
  html: `<div style="width:30px;height:30px;border-radius:50% 50% 50% 4px;background:#2563eb;border:3px solid #fff;box-shadow:0 2px 8px rgba(0,0,0,.35);transform:rotate(-45deg)"></div>`,
  iconSize: [30, 30],
  iconAnchor: [15, 30],
});

function ClickToPlace({ onPick }: { onPick: (lat: number, lng: number) => void }) {
  useMapEvents({ click(e) { onPick(e.latlng.lat, e.latlng.lng); } });
  return null;
}

function Recenter({ lat, lng }: { lat: number | null; lng: number | null }) {
  const map = useMap();
  useEffect(() => {
    if (lat == null || lng == null) return;
    map.flyTo([lat, lng], Math.max(map.getZoom(), 16), { duration: 0.5 });
  }, [lat, lng, map]);
  return null;
}

export default function LocationPickerMap({ lat, lng, onPick, className }: {
  lat: number | null;
  lng: number | null;
  onPick: (lat: number, lng: number, source: "map" | "device") => void;
  className?: string;
}) {
  const markerRef = useRef<L.Marker | null>(null);
  const [locating, setLocating] = useState(false);

  function useMyLocation() {
    if (!navigator.geolocation) return;
    setLocating(true);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setLocating(false);
        onPick(Number(pos.coords.latitude.toFixed(6)), Number(pos.coords.longitude.toFixed(6)), "device");
      },
      () => setLocating(false),
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  return (
    <div className={"relative overflow-hidden rounded-xl border border-line " + (className ?? "h-72")}>
      <MapContainer
        center={lat != null && lng != null ? [lat, lng] : [20, 0]}
        zoom={lat != null && lng != null ? 16 : 2}
        className="h-full w-full"
        scrollWheelZoom
        worldCopyJump
      >
        <TileLayer attribution={MAP_TILE_ATTRIBUTION} url={MAP_TILE_URL} maxZoom={19} />
        <ClickToPlace onPick={(a, b) => onPick(Number(a.toFixed(6)), Number(b.toFixed(6)), "map")} />
        {lat != null && lng != null && (
          <Marker
            draggable
            ref={markerRef}
            position={[lat, lng]}
            icon={pin}
            eventHandlers={{
              dragend: () => {
                const m = markerRef.current;
                if (!m) return;
                const p = m.getLatLng();
                onPick(Number(p.lat.toFixed(6)), Number(p.lng.toFixed(6)), "map");
              },
            }}
          />
        )}
        <Recenter lat={lat} lng={lng} />
      </MapContainer>
      <button
        type="button"
        onClick={useMyLocation}
        className="absolute right-2 top-2 z-[1000] inline-flex items-center gap-1.5 rounded-lg bg-white px-3 py-2 text-xs font-semibold text-navy-900 shadow-md ring-1 ring-line hover:bg-soft"
      >
        {locating ? <Loader2 className="size-3.5 animate-spin" /> : <LocateFixed className="size-3.5 text-primary-600" />}
        {locating ? "Locating..." : "Use my location"}
      </button>
      <div className="pointer-events-none absolute bottom-2 left-2 z-[1000] rounded-md bg-white/95 px-2 py-1 text-[11px] font-medium text-navy-700 shadow ring-1 ring-line">
        {lat != null && lng != null
          ? `${lat.toFixed(6)}, ${lng.toFixed(6)} - drag the pin to your exact entrance`
          : "Tap the map to drop your business pin"}
      </div>
    </div>
  );
}
'@
Write-New "src/components/map/location-picker-map.tsx" $pickerMap

$picker = @'
"use client";

import dynamic from "next/dynamic";
import { MapPin } from "lucide-react";

const LocationPickerMap = dynamic(() => import("./location-picker-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-72 place-items-center rounded-xl border border-line bg-soft">
      <div className="text-center">
        <MapPin className="mx-auto size-6 text-primary-600" />
        <p className="mt-2 text-xs text-navy-600">Loading map...</p>
      </div>
    </div>
  ),
});

export function LocationPicker(props: {
  lat: number | null;
  lng: number | null;
  onPick: (lat: number, lng: number, source: "map" | "device") => void;
  className?: string;
}) {
  return <LocationPickerMap {...props} />;
}
'@
Write-New "src/components/map/location-picker.tsx" $picker

$profileMap = @'
"use client";

import dynamic from "next/dynamic";
import { ExternalLink, MapPin } from "lucide-react";
import { buttonClasses } from "@/components/ui";

const LeafletMap = dynamic(() => import("./leaflet-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-full place-items-center bg-soft">
      <MapPin className="size-6 animate-pulse text-primary-600" />
    </div>
  ),
});

export function ProfileMap({ lat, lng, name, address, className }: {
  lat: number | null;
  lng: number | null;
  name: string;
  address?: string | null;
  className?: string;
}) {
  if (lat == null || lng == null) {
    return (
      <div className={"flex flex-col items-start justify-center gap-2 bg-soft p-4 " + (className ?? "h-48")}>
        <p className="flex items-start gap-2 text-sm text-navy-700">
          <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
          {address || "Map pin not added yet."}
        </p>
        {address && (
          <a
            href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(address)}`}
            target="_blank" rel="noopener noreferrer"
            className={buttonClasses("outline", "sm")}
          >
            Find on Google Maps <ExternalLink className="size-3.5" />
          </a>
        )}
      </div>
    );
  }
  return (
    <div className={className ?? "h-48"}>
      <LeafletMap points={[{ id: "primary", name, slug: "", lat, lng, address: address ?? undefined }]} />
    </div>
  );
}
'@
Write-New "src/components/map/profile-map.tsx" $profileMap

$countrySelect = @'
"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { Check, ChevronDown, Search } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { cn } from "@/lib/utils";

type CountryOption = { code: string; name: string; listings_enabled: boolean };

export function flagEmoji(code: string) {
  return code.toUpperCase().replace(/./g, (c) => String.fromCodePoint(127397 + c.charCodeAt(0)));
}

export function CountrySelect({ id, value, onChange }: {
  id?: string;
  value: string;
  onChange: (code: string) => void;
}) {
  const [countries, setCountries] = useState<CountryOption[]>([]);
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState("");
  const [loading, setLoading] = useState(true);
  const rootRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const supabase = createClient();
      const { data } = await supabase
        .from("country_listing_status")
        .select("code,name,listings_enabled")
        .order("listings_enabled", { ascending: false })
        .order("name");
      if (!cancelled) {
        setCountries((data ?? []) as CountryOption[]);
        setLoading(false);
      }
    })();
    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    function onDoc(e: MouseEvent) {
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", onDoc);
    return () => document.removeEventListener("mousedown", onDoc);
  }, []);

  const selected = countries.find((c) => c.code === value);
  const filtered = useMemo(() => {
    const t = q.trim().toLowerCase();
    return t ? countries.filter((c) => c.name.toLowerCase().includes(t) || c.code.toLowerCase() === t) : countries;
  }, [countries, q]);

  return (
    <div ref={rootRef} className="relative">
      <button
        id={id} type="button"
        onClick={() => setOpen((o) => !o)}
        aria-haspopup="listbox" aria-expanded={open}
        className="flex h-11 w-full items-center justify-between rounded-lg border border-line bg-white px-3 text-left text-sm"
      >
        <span className="truncate">
          {selected ? `${flagEmoji(selected.code)} ${selected.name}` : loading ? "Loading countries..." : "Select country"}
        </span>
        <ChevronDown className="size-4 shrink-0 text-navy-600" />
      </button>
      {open && (
        <div className="absolute z-[1100] mt-1 w-full overflow-hidden rounded-lg border border-line bg-white shadow-lg">
          <div className="flex items-center gap-2 border-b border-line px-3">
            <Search className="size-4 text-navy-600" />
            <input
              autoFocus value={q}
              onChange={(e) => setQ(e.target.value)}
              onKeyDown={(e) => e.key === "Escape" && setOpen(false)}
              placeholder="Search 200+ countries..."
              className="h-10 w-full text-sm outline-none"
            />
          </div>
          <ul role="listbox" className="max-h-64 overflow-y-auto py-1">
            {filtered.map((c) => (
              <li key={c.code}>
                <button
                  type="button" role="option" aria-selected={c.code === value}
                  disabled={!c.listings_enabled}
                  onClick={() => { onChange(c.code); setOpen(false); setQ(""); }}
                  className={cn(
                    "flex w-full items-center gap-2 px-3 py-2 text-left text-sm",
                    c.listings_enabled ? "hover:bg-soft" : "cursor-not-allowed opacity-50",
                    c.code === value && "bg-soft font-semibold"
                  )}
                >
                  <span>{flagEmoji(c.code)}</span>
                  <span className="flex-1 truncate">{c.name}</span>
                  {!c.listings_enabled && (
                    <span className="text-[10px] font-semibold uppercase text-navy-600">Coming soon</span>
                  )}
                  {c.code === value && <Check className="size-4 text-primary-600" />}
                </button>
              </li>
            ))}
            {!filtered.length && <li className="px-3 py-2 text-sm text-navy-600">No country matches.</li>}
          </ul>
        </div>
      )}
    </div>
  );
}
'@
Write-New "src/components/geo/country-select.tsx" $countrySelect

$geoInput = @'
"use client";

import { Input } from "@/components/ui";

export function GeoInput({ id, value, onChange, options, placeholder, maxLength = 80, required, loading }: {
  id: string;
  value: string;
  onChange: (v: string) => void;
  options: string[];
  placeholder?: string;
  maxLength?: number;
  required?: boolean;
  loading?: boolean;
}) {
  return (
    <>
      <Input
        id={id}
        list={`${id}-options`}
        value={value}
        required={required}
        maxLength={maxLength}
        placeholder={loading ? "Loading..." : placeholder}
        onChange={(e) => onChange(e.target.value)}
        autoComplete="off"
      />
      <datalist id={`${id}-options`}>
        {options.map((o) => <option key={o} value={o} />)}
      </datalist>
    </>
  );
}
'@
Write-New "src/components/geo/geo-input.tsx" $geoInput

$autocomplete = @'
"use client";

import { useEffect, useRef, useState } from "react";
import { Loader2, MapPin } from "lucide-react";
import { Input } from "@/components/ui";
import type { AddressSuggestion } from "@/lib/geo/types";

export function AddressAutocomplete({ id, value, onChange, onSelect, countryCode, placeholder }: {
  id: string;
  value: string;
  onChange: (v: string) => void;
  onSelect: (s: AddressSuggestion) => void;
  countryCode?: string;
  placeholder?: string;
}) {
  const [items, setItems] = useState<AddressSuggestion[]>([]);
  const [open, setOpen] = useState(false);
  const [loading, setLoading] = useState(false);
  const [active, setActive] = useState(-1);
  const skipNext = useRef(false);
  const boxRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (skipNext.current) { skipNext.current = false; return; }
    const q = value.trim();
    if (q.length < 3) { setItems([]); setOpen(false); return; }
    const ctrl = new AbortController();
    const t = setTimeout(async () => {
      setLoading(true);
      try {
        const res = await fetch(
          `/api/geo/search?q=${encodeURIComponent(q)}${countryCode ? `&country=${countryCode}` : ""}`,
          { signal: ctrl.signal }
        );
        const json = await res.json();
        const results = (json.results ?? []) as AddressSuggestion[];
        setItems(results);
        setOpen(results.length > 0);
        setActive(-1);
      } catch { /* aborted or offline */ } finally { setLoading(false); }
    }, 350);
    return () => { clearTimeout(t); ctrl.abort(); };
  }, [value, countryCode]);

  useEffect(() => {
    function onDoc(e: MouseEvent) {
      if (boxRef.current && !boxRef.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", onDoc);
    return () => document.removeEventListener("mousedown", onDoc);
  }, []);

  function pick(s: AddressSuggestion) {
    skipNext.current = true;
    onChange(s.addressLine1 ?? s.name ?? s.label);
    onSelect(s);
    setOpen(false);
    setItems([]);
  }

  return (
    <div ref={boxRef} className="relative">
      <div className="relative">
        <Input
          id={id} value={value} maxLength={200} autoComplete="off"
          placeholder={placeholder ?? "Start typing your street address..."}
          onChange={(e) => onChange(e.target.value)}
          onKeyDown={(e) => {
            if (!open || !items.length) return;
            if (e.key === "ArrowDown") { e.preventDefault(); setActive((a) => Math.min(a + 1, items.length - 1)); }
            else if (e.key === "ArrowUp") { e.preventDefault(); setActive((a) => Math.max(a - 1, 0)); }
            else if (e.key === "Enter" && active >= 0) { e.preventDefault(); pick(items[active]); }
            else if (e.key === "Escape") setOpen(false);
          }}
        />
        {loading && <Loader2 className="absolute right-3 top-1/2 size-4 -translate-y-1/2 animate-spin text-navy-600" />}
      </div>
      {open && (
        <ul role="listbox" className="absolute z-[1100] mt-1 max-h-64 w-full overflow-y-auto rounded-lg border border-line bg-white py-1 shadow-lg">
          {items.map((s, i) => (
            <li key={s.placeId + i}>
              <button
                type="button" role="option" aria-selected={i === active}
                onMouseEnter={() => setActive(i)}
                onClick={() => pick(s)}
                className={"flex w-full items-start gap-2 px-3 py-2 text-left text-sm " + (i === active ? "bg-soft" : "")}
              >
                <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <span>{s.label}</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
'@
Write-New "src/components/geo/address-autocomplete.tsx" $autocomplete

$locationsBlock = @'
import Link from "next/link";
import { MapPin, Navigation } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";
import { BusinessMap, type MapPoint } from "@/components/map/business-map";

export async function LocationsBlock({ businessId, primaryId }: { businessId: string; primaryId: string | null }) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_locations")
    .select("id,name,city,state_region,address_line1,postal_code,country_code,latitude,longitude,is_primary,country:countries(name)")
    .eq("business_id", businessId);
  if (error || !data) return null;
  const rows = data as any[];
  const others = rows.filter((l) => l.id !== primaryId && !l.is_primary);
  if (!others.length) return null;

  const fmt = (l: any) =>
    [l.address_line1, l.city, [l.state_region, l.postal_code].filter(Boolean).join(" "), l.country?.name ?? l.country_code]
      .filter(Boolean).join(", ");

  const points: MapPoint[] = rows
    .filter((l) => l.latitude != null && l.longitude != null)
    .map((l) => ({
      id: l.id, name: l.name ?? l.city ?? "Branch", slug: l.id,
      href: `/location/${l.id}`, lat: l.latitude, lng: l.longitude, address: fmt(l),
    }));

  return (
    <section aria-label="More locations" className="space-y-3">
      <h2 className="text-sm font-extrabold text-navy-900">More locations</h2>
      {points.length > 0 && (
        <div className="h-64 overflow-hidden rounded-xl border border-line">
          <BusinessMap points={points} />
        </div>
      )}
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
        {others.map((l) => (
          <Card key={l.id} className="p-3">
            <Link href={`/location/${l.id}`} className="flex items-start gap-2 hover:underline">
              <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name ?? l.city}</p>
                <p className="text-xs text-navy-600">{fmt(l)}</p>
              </div>
            </Link>
            {l.latitude != null && l.longitude != null && (
              <a
                href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`}
                target="_blank" rel="noopener noreferrer"
                className="mt-2 inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"
              >
                <Navigation className="size-3" /> Directions
              </a>
            )}
          </Card>
        ))}
      </div>
    </section>
  );
}
'@
Write-New "src/components/profile/locations-block.tsx" $locationsBlock

$locationPage = @'
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { MapPin, ArrowLeft, ExternalLink } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, buttonClasses } from "@/components/ui";
import { ProfileMap } from "@/components/map/profile-map";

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
    .select("id,name,address_line1,address_line2,district,city,state_region,country_code,postal_code,latitude,longitude,business:businesses(id,name,slug),country:countries(name)")
    .eq("id", id).maybeSingle();
  if (!loc) notFound();
  const l = loc as any;
  const b = l.business;
  const address = [
    l.address_line1, l.address_line2, l.district, l.city,
    [l.state_region, l.postal_code].filter(Boolean).join(" "),
    l.country?.name ?? l.country_code,
  ].filter(Boolean).join(", ");
  const hasPin = l.latitude != null && l.longitude != null;
  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      {b && <Link href={`/${b.slug}`} className="inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"><ArrowLeft className="size-3" /> {b.name}</Link>}
      <h1 className="mt-2 text-2xl font-extrabold text-navy-900">{l.name ?? l.city}</h1>
      <p className="mt-1 flex items-start gap-2 text-sm text-navy-600"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}</p>
      <Card className="mt-4 overflow-hidden">
        <ProfileMap lat={l.latitude ?? null} lng={l.longitude ?? null} name={l.name ?? l.city ?? b?.name ?? "Business location"} address={address} className="h-80" />
        {hasPin && (
          <div className="flex flex-wrap gap-2 p-3">
            <a href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm")}>Get directions</a>
            <a href={`https://www.openstreetmap.org/?mlat=${l.latitude}&mlon=${l.longitude}#map=17/${l.latitude}/${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("outline", "sm")}>Open in OpenStreetMap <ExternalLink className="size-3.5" /></a>
          </div>
        )}
      </Card>
    </div>
  );
}
'@
Write-New "src/app/(public)/location/[id]/page.tsx" $locationPage

Write-Host "== 4/5 Patch wizard.tsx ==" -ForegroundColor Cyan
$wiz = "src/components/business/wizard/wizard.tsx"

Patch-Text $wiz @'
import { cn, looksLikeUrl, normalizeUrl, normalizeWhatsAppUrl } from "@/lib/utils";
'@ @'
import { cn, looksLikeUrl, normalizeUrl, normalizeWhatsAppUrl } from "@/lib/utils";
import { CountrySelect } from "@/components/geo/country-select";
import { GeoInput } from "@/components/geo/geo-input";
import { AddressAutocomplete } from "@/components/geo/address-autocomplete";
import { LocationPicker } from "@/components/map/location-picker";
import type { AddressSuggestion } from "@/lib/geo/types";
'@ "wizard imports"

Patch-Slice $wiz "    step2: {" "    step3: {" @'
    step2: {
      locationName: initialPayload?.step2?.locationName ?? "",
      countryCode: initialPayload?.step2?.countryCode ?? "NG",
      stateRegion: initialPayload?.step2?.stateRegion ?? "",
      city: initialPayload?.step2?.city ?? "",
      district: initialPayload?.step2?.district ?? "",
      addressLine1: initialPayload?.step2?.addressLine1 ?? "",
      addressLine2: initialPayload?.step2?.addressLine2 ?? "",
      postalCode: initialPayload?.step2?.postalCode ?? "",
      latitude: initialPayload?.step2?.latitude ?? "",
      longitude: initialPayload?.step2?.longitude ?? "",
      formattedAddress: initialPayload?.step2?.formattedAddress ?? "",
      placeId: initialPayload?.step2?.placeId ?? "",
      locationSource: initialPayload?.step2?.locationSource ?? "manual",
      locationAccuracy: initialPayload?.step2?.locationAccuracy ?? "",
    },
'@ "wizard step2 state" "formattedAddress: initialPayload"

Patch-Text $wiz @'
  function set<K extends keyof typeof form>(k: K, v: (typeof form)[K]) {
    setForm((f) => ({ ...f, [k]: v }));
  }
'@ @'
  function set<K extends keyof typeof form>(
    k: K,
    v: (typeof form)[K] | ((prev: (typeof form)[K]) => (typeof form)[K])
  ) {
    setForm((f) => ({ ...f, [k]: typeof v === "function" ? (v as (prev: any) => any)(f[k]) : v }));
  }
'@ "wizard set() helper"

Patch-Text $wiz `
  '!form.step2.locationName || !form.step2.city' `
  '!form.step2.locationName || !form.step2.city || !form.step2.countryCode' `
  "wizard nextDisabled"

$step2New = @'
function Step2({ form, set, businessName }: { form: any; set: (v: any) => void; businessName: string }) {
  const [regions, setRegions] = useState<{ code: string; name: string }[]>([]);
  const [cities, setCities] = useState<string[]>([]);
  const [reverseBusy, setReverseBusy] = useState(false);

  // States/provinces for the selected country (CDN-cached).
  useEffect(() => {
    let cancelled = false;
    setRegions([]);
    if (!form.countryCode) return;
    fetch(`/api/geo/regions?country=${form.countryCode}`)
      .then((r) => r.json())
      .then((j) => { if (!cancelled) setRegions(j.regions ?? []); })
      .catch(() => {});
    return () => { cancelled = true; };
  }, [form.countryCode]);

  // Cities when the region matches a known state/province; free text always works.
  useEffect(() => {
    let cancelled = false;
    setCities([]);
    const region = regions.find(
      (r) => r.name.toLowerCase() === String(form.stateRegion ?? "").trim().toLowerCase()
    );
    if (!form.countryCode || !region) return;
    fetch(`/api/geo/cities?country=${form.countryCode}&state=${encodeURIComponent(region.code)}`)
      .then((r) => r.json())
      .then((j) => { if (!cancelled) setCities((j.cities ?? []).map((c: { name: string }) => c.name)); })
      .catch(() => {});
    return () => { cancelled = true; };
  }, [form.countryCode, form.stateRegion, regions]);

  function applySuggestion(s: AddressSuggestion) {
    set({
      ...form,
      addressLine1: s.addressLine1 ?? s.name ?? form.addressLine1,
      district: s.district ?? form.district,
      city: s.city ?? form.city,
      stateRegion: s.stateRegion ?? form.stateRegion,
      postalCode: s.postalCode ?? form.postalCode,
      latitude: s.lat.toFixed(6),
      longitude: s.lng.toFixed(6),
      formattedAddress: s.label,
      placeId: s.placeId,
      locationSource: "osm",
      locationAccuracy: s.accuracy,
    });
  }

  async function onPick(lat: number, lng: number, source: "map" | "device") {
    set((prev: any) => ({
      ...prev,
      latitude: lat.toFixed(6),
      longitude: lng.toFixed(6),
      locationSource: source === "device" ? "device" : "manual",
      locationAccuracy: "rooftop",
    }));
    // Reverse-geocode: fill only fields the owner hasn't typed yet.
    setReverseBusy(true);
    try {
      const res = await fetch(`/api/geo/reverse?lat=${lat}&lng=${lng}`);
      const j = await res.json();
      const s: AddressSuggestion | null = j.result ?? null;
      if (s) {
        set((prev: any) => ({
          ...prev,
          addressLine1: prev.addressLine1 || s.addressLine1 || s.name || "",
          district: prev.district || s.district || "",
          city: prev.city || s.city || "",
          stateRegion: prev.stateRegion || s.stateRegion || "",
          postalCode: prev.postalCode || s.postalCode || "",
          formattedAddress: s.label,
          placeId: prev.placeId || s.placeId,
        }));
      }
    } catch { /* keep the coordinates even if reverse geocoding fails */ }
    finally { setReverseBusy(false); }
  }

  const latNum = form.latitude === "" ? null : Number(form.latitude);
  const lngNum = form.longitude === "" ? null : Number(form.longitude);

  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Location</h2>
      <Field label="Location name" htmlFor="locationName">
        <Input
          id="locationName" required maxLength={120}
          value={form.locationName}
          onChange={(e) => set({ ...form, locationName: e.target.value })}
          placeholder={businessName ? `e.g. ${businessName} - Lagos branch` : "e.g. Main branch"}
        />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Country" htmlFor="countryCode">
          <CountrySelect
            id="countryCode"
            value={form.countryCode}
            onChange={(code) => set({ ...form, countryCode: code, stateRegion: "", city: "" })}
          />
        </Field>
        <Field label="State / province / region" htmlFor="stateRegion">
          <GeoInput
            id="stateRegion"
            value={form.stateRegion}
            onChange={(v) => set({ ...form, stateRegion: v, city: "" })}
            options={regions.map((r) => r.name)}
            placeholder="Type or pick"
          />
        </Field>
        <Field label="City / town" htmlFor="city">
          <GeoInput
            id="city" required
            value={form.city}
            onChange={(v) => set({ ...form, city: v })}
            options={cities}
            placeholder="Type or pick"
          />
        </Field>
      </div>
      <Field label="Street address" htmlFor="addressLine1">
        <AddressAutocomplete
          id="addressLine1"
          value={form.addressLine1}
          countryCode={form.countryCode}
          onChange={(v) => set({ ...form, addressLine1: v, placeId: "", locationSource: "manual" })}
          onSelect={applySuggestion}
        />
        <p className="mt-1 text-xs text-navy-600">
          Pick a suggestion to auto-fill the map pin, region and postal code - or type it manually.
        </p>
      </Field>
      <div className="grid gap-4 md:grid-cols-2">
        <Field label="Apartment / suite / building (optional)" htmlFor="addressLine2">
          <Input id="addressLine2" maxLength={200} value={form.addressLine2}
            onChange={(e) => set({ ...form, addressLine2: e.target.value })} />
        </Field>
        <Field label="District / neighbourhood (optional)" htmlFor="district">
          <Input id="district" maxLength={120} value={form.district}
            onChange={(e) => set({ ...form, district: e.target.value })} />
        </Field>
      </div>
      <Field label="Postal / ZIP code (optional)" htmlFor="postalCode">
        <Input id="postalCode" maxLength={20} value={form.postalCode}
          onChange={(e) => set({ ...form, postalCode: e.target.value })} className="md:max-w-[200px]" />
      </Field>
      <div>
        <p className="mb-1.5 text-sm font-medium text-navy-900">Business pin</p>
        <p className="mb-2 text-xs text-navy-600">
          Drop the pin on your exact entrance - customers will use it for directions.
          {reverseBusy ? " Looking up address..." : ""}
        </p>
        <LocationPicker
          lat={Number.isFinite(latNum) ? latNum : null}
          lng={Number.isFinite(lngNum) ? lngNum : null}
          onPick={onPick}
          className="h-72"
        />
      </div>
      <details className="rounded-lg border border-line p-3">
        <summary className="cursor-pointer text-xs font-semibold text-navy-700">
          Advanced: enter GPS coordinates manually
        </summary>
        <div className="mt-3 grid gap-4 md:grid-cols-2">
          <Field label="Latitude" htmlFor="latitude">
            <Input id="latitude" type="number" step="any" value={form.latitude}
              onChange={(e) => set({ ...form, latitude: e.target.value, locationSource: "manual" })}
              placeholder="-90 to 90" />
          </Field>
          <Field label="Longitude" htmlFor="longitude">
            <Input id="longitude" type="number" step="any" value={form.longitude}
              onChange={(e) => set({ ...form, longitude: e.target.value, locationSource: "manual" })}
              placeholder="-180 to 180" />
          </Field>
        </div>
      </details>
      {form.formattedAddress && (
        <p className="rounded-lg bg-soft p-3 text-xs text-navy-700">
          <MapPin className="mr-1 inline size-3.5 text-primary-600" />
          {form.formattedAddress}
        </p>
      )}
    </div>
  );
}

'@
Patch-Slice $wiz "function Step2(" "function Step3(" $step2New "wizard Step2 component" "const [regions, setRegions]"

Write-Host "== 5/5 Patch actions.ts, profile page, discover map ==" -ForegroundColor Cyan
$act = "src/lib/business/actions.ts"

Patch-Slice $act "const locationSchema = z.object({" "// Final submit:" @'
const optionalCoord = (min: number, max: number) =>
  z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(min).max(max).optional());

const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().trim().length(2, "Choose the business country.").transform((v) => v.toUpperCase()),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().min(1, "City is required.").max(80),
  district: z.string().trim().max(120).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  addressLine2: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: optionalCoord(-90, 90),
  longitude: optionalCoord(-180, 180),
  formattedAddress: z.string().trim().max(500).optional().or(z.literal("")),
  placeId: z.string().trim().max(200).optional().or(z.literal("")),
  locationSource: z.enum(["manual", "osm", "google", "device", "import"]).default("manual"),
  locationAccuracy: z.enum(["rooftop", "building", "street", "locality", "approximate"]).optional().or(z.literal("")),
}).superRefine((v, ctx) => {
  if ((v.latitude == null) !== (v.longitude == null)) {
    ctx.addIssue({ code: "custom", path: ["latitude"], message: "Provide both latitude and longitude, or leave both empty." });
  }
});

'@ "actions locationSchema" "const optionalCoord"

Patch-Text $act @'
      latitude: "Latitude", longitude: "Longitude",
'@ @'
      latitude: "Latitude", longitude: "Longitude",
      district: "District", addressLine2: "Address line 2",
      formattedAddress: "Formatted address", placeId: "Place ID",
      locationSource: "Location source", locationAccuracy: "Location accuracy",
'@ "actions labels"

Patch-Through $act "const { data: loc, error: locErr } = await supabase" ".single();" @'
const { data: loc, error: locErr } = await supabase
    .from("business_locations")
    .insert({
      business_id: biz.id,
      name: step2.data.locationName,
      slug: `${step1.data.slug}-${slugify(step2.data.locationName || step2.data.city || "main")}`,
      country_code: step2.data.countryCode || null,
      state_region: step2.data.stateRegion || null,
      city: step2.data.city || null,
      district: step2.data.district || null,
      address_line1: step2.data.addressLine1 || null,
      address_line2: step2.data.addressLine2 || null,
      postal_code: step2.data.postalCode || null,
      latitude: step2.data.latitude ?? null,
      longitude: step2.data.longitude ?? null,
      formatted_address: step2.data.formattedAddress || null,
      place_id: step2.data.placeId || null,
      location_source: step2.data.locationSource,
      location_accuracy: step2.data.locationAccuracy || null,
      is_primary: true,
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
'@ "actions location insert" "location_source: step2.data.locationSource"

$pub = "src/app/(public)/[slug]/page.tsx"

Patch-Regex $pub 'locations:business_locations\(\s*id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude, is_primary\s*\)' @'
locations:business_locations(
    id, name, address_line1, address_line2, district, city, state_region, country_code, postal_code, latitude, longitude, is_primary,
    country:countries(name)
  )
'@ "profile BUSINESS_SELECT" "country:countries(name)"

Patch-Text $pub @'
const addressText = loc ? [loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ") : null;
'@ @'
const addressText = loc
  ? [
      loc.address_line1,
      loc.address_line2,
      loc.district,
      loc.city,
      [loc.state_region, loc.postal_code].filter(Boolean).join(" "),
      loc.country?.name ?? loc.country_code,
    ].filter(Boolean).join(", ")
  : null;
'@ "profile addressText"

# Remove the old iframe MapEmbed function
$pubFull = Join-Path $root $pub
$pubContent = Read-Repo $pub
if ($pubContent.Contains("function MapEmbed(")) {
  $i = $pubContent.IndexOf("function MapEmbed(")
  $j = $pubContent.IndexOf("`n}", $i)
  if ($j -ge 0) {
    Save-Repo $pub ($pubContent.Substring(0, $i) + $pubContent.Substring($j + 2))
    Write-Host "  patched  profile remove MapEmbed" -ForegroundColor Green
  } else {
    $script:Warns += "$pub :: remove MapEmbed (end)"
    Write-Host "  WARNING: MapEmbed end not found" -ForegroundColor Yellow
  }
} else {
  Write-Host "  already: profile remove MapEmbed" -ForegroundColor DarkGray
}

# Add ProfileMap import at the top if missing
$pubContent = Read-Repo $pub
if (!$pubContent.Contains("components/map/profile-map")) {
  Save-Repo $pub ("import { ProfileMap } from `"@/components/map/profile-map`";`n" + $pubContent)
  Write-Host "  patched  profile ProfileMap import" -ForegroundColor Green
} else {
  Write-Host "  already: profile ProfileMap import" -ForegroundColor DarkGray
}

Patch-Text $pub '<div className="h-48"><MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} /></div>' `
  '<ProfileMap lat={loc.latitude ?? null} lng={loc.longitude ?? null} name={b.name} address={addressText} className="h-48" />' `
  "profile mobile map"

Patch-Text $pub '<div className="h-56"><MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} /></div>' `
  '<ProfileMap lat={loc.latitude ?? null} lng={loc.longitude ?? null} name={b.name} address={addressText} className="h-56" />' `
  "profile desktop map"

Patch-Text $pub '{loc?.latitude && loc?.longitude && (' '{loc && (' "profile map conditions"

Patch-Text $pub @'
<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "m-3")}>Get directions</a>
'@ @'
{loc.latitude != null && loc.longitude != null && (<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "m-3")}>Get directions</a>)}
'@ "profile mobile directions guard"

Patch-Text $pub @'
<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "flex-1")}>Get directions</a>
'@ @'
{loc.latitude != null && loc.longitude != null && (<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "flex-1")}>Get directions</a>)}
'@ "profile desktop directions guard"

Patch-Text "src/components/map/discover-map.tsx" @'
    const map = L.map(mapEl.current, { scrollWheelZoom: true }).setView([9.08, 7.49], 6);
    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", { attribution: "&copy; OpenStreetMap", maxZoom: 19 }).addTo(map);
'@ @'
    const map = L.map(mapEl.current, { scrollWheelZoom: true, worldCopyJump: true }).setView([20, 0], 2);
    L.tileLayer(
      process.env.NEXT_PUBLIC_MAP_TILE_URL ?? "https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png",
      { attribution: process.env.NEXT_PUBLIC_MAP_ATTRIBUTION ?? '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors &copy; <a href="https://carto.com/attributions">CARTO</a>', maxZoom: 19 }
    ).addTo(map);
'@ "discover map tiles"

Write-Host ""
Write-Host "================ DONE ================" -ForegroundColor Cyan
if ($script:Warns.Count -gt 0) {
  Write-Host "WARNINGS (paste these back to me before continuing):" -ForegroundColor Yellow
  $script:Warns | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
} else {
  Write-Host "All patches applied cleanly." -ForegroundColor Green
}
Write-Host ""
Write-Host "Now run these commands in order:" -ForegroundColor Cyan
Write-Host "  npx supabase db push"
Write-Host "  node scripts/seed-world-countries.mjs"
Write-Host "  npm run typecheck"
Write-Host "  npm run build"
Write-Host "  npm run dev"