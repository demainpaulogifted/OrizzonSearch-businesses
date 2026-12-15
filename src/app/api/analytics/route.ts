import { NextResponse } from "next/server";
import { recordEvent } from "@/lib/analytics";

export const runtime = "nodejs";

export async function POST(req: Request) {
  try {
    const form = await req.formData();
    const businessId = form.get("businessId");
    const eventType = form.get("eventType") as "view" | "call_click" | "website_click" | "direction_click";
    if (typeof businessId !== "string" || !/^[0-9a-f-]{36}$/i.test(businessId)) {
      return NextResponse.json({ ok: false }, { status: 400 });
    }
    if (!["view","call_click","website_click","direction_click"].includes(eventType)) {
      return NextResponse.json({ ok: false }, { status: 400 });
    }
    await recordEvent({
      businessId,
      eventType,
      request: { ip: req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? null, userAgent: req.headers.get("user-agent") },
      referrer: req.headers.get("referer"),
    });
    return NextResponse.json({ ok: true });
  } catch (e) {
    return NextResponse.json({ ok: false, error: (e as Error).message }, { status: 500 });
  }
}