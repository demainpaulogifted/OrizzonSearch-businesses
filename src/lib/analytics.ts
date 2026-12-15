import "server-only";
import { createHash } from "node:crypto";
import { createClient } from "@/lib/supabase/server";

// Privacy-preserving visitor fingerprint.
// Combines IP + UA + UTC date + app salt, then SHA-256.
// Raw IP is never persisted; this is a one-way hash.
function visitorHash(req: { ip?: string | null; userAgent?: string | null }, salt: string): string {
  const day = new Date().toISOString().slice(0, 10);
  const raw = `${req.ip ?? "unknown"}|${req.userAgent ?? "unknown"}|${day}|${salt}`;
  return createHash("sha256").update(raw).digest("hex");
}

function safeString(v: unknown): string | null {
  if (typeof v !== "string" || !v) return null;
  return v.slice(0, 200);
}

type EventPayload = {
  businessId: string;
  eventType: "view" | "call_click" | "website_click" | "direction_click";
  request: { ip?: string | null; userAgent?: string | null };
  geo?: { country?: string | null; state?: string | null; city?: string | null };
  referrer?: string | null;
};

export async function recordEvent(p: EventPayload): Promise<void> {
  try {
    const supabase = await createClient();
    const salt = process.env.VISITOR_HASH_SALT ?? "orizzonsearch-default-salt";
    const { error } = await supabase.from("profile_views").insert({
      business_id: p.businessId,
      visitor_hash: visitorHash(p.request, salt),
      event_type: p.eventType,
      country: safeString(p.geo?.country),
      state_region: safeString(p.geo?.state),
      city: safeString(p.geo?.city),
      referrer: safeString(p.referrer),
    });
    if (error) console.warn("[analytics] insert failed:", error.message);
  } catch (e) {
    console.warn("[analytics] unexpected error:", e);
  }
}