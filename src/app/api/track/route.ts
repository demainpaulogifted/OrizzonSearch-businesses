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