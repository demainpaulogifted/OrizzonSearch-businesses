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