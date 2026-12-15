// Haversine distance in km between two lat/lng points.
export function haversineKm(
  lat1: number, lon1: number, lat2: number, lon2: number
): number {
  const R = 6371;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

export function clampRadius(r: unknown): number {
  const n = typeof r === "number" ? r : Number(r);
  if (!Number.isFinite(n) || n <= 0) return 10;
  return Math.min(50, Math.max(1, Math.round(n)));
}

// SQL haversine expression for Postgres.
export const HAVERSINE_SQL = `
  (
    6371 * acos(
      least(1.0,
        cos(radians($1)) * cos(radians(bl.latitude)) *
        cos(radians(bl.longitude) - radians($2)) +
        sin(radians($1)) * sin(radians(bl.latitude))
      )
    )
  )
`;