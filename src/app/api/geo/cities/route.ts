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