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