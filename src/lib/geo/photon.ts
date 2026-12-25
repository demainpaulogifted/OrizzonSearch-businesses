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