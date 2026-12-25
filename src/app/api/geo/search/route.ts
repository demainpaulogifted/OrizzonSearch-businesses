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