"use server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { slugify } from "@/lib/slug";
import type { ActionState } from "@/lib/validation";

const eventSchema = z.object({
  name: z.string().trim().min(3).max(140),
  categoryId: z.string().uuid(),
  hostLocationId: z.string().uuid(),
  description: z.string().trim().max(3000).optional().or(z.literal("")),
  venueName: z.string().trim().min(2).max(200),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  city: z.string().trim().max(80).optional().or(z.literal("")),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  countryCode: z.string().length(2).optional().or(z.literal("")),
  latitude: z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(-90).max(90).optional()),
  longitude: z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(-180).max(180).optional()),
  startsAt: z.string().datetime(),
  endsAt: z.string().datetime(),
  organizerName: z.string().trim().max(140).optional().or(z.literal("")),
  organizerContact: z.string().trim().max(140).optional().or(z.literal("")),
  ticketUrl: z.string().trim().url().optional().or(z.literal("")),
  registrationUrl: z.string().trim().url().optional().or(z.literal("")),
});

export async function createEvent(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to create an event." };

  const parsed = eventSchema.safeParse({
    name: formData.get("name"),
    categoryId: formData.get("categoryId"),
    hostLocationId: formData.get("hostLocationId"),
    description: formData.get("description"),
    venueName: formData.get("venueName"),
    addressLine1: formData.get("addressLine1"),
    city: formData.get("city"),
    stateRegion: formData.get("stateRegion"),
    countryCode: formData.get("countryCode"),
    latitude: formData.get("latitude"),
    longitude: formData.get("longitude"),
    startsAt: formData.get("startsAt"),
    endsAt: formData.get("endsAt"),
    organizerName: formData.get("organizerName"),
    organizerContact: formData.get("organizerContact"),
    ticketUrl: formData.get("ticketUrl"),
    registrationUrl: formData.get("registrationUrl"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };
  const eventStarts = new Date(parsed.data.startsAt);
  const eventEnds = new Date(parsed.data.endsAt);
  if (Number.isNaN(eventStarts.getTime()) || Number.isNaN(eventEnds.getTime()) || eventEnds <= eventStarts || eventStarts <= new Date()) return { ok: false, message: null, error: 'The event must start in the future and end after its start.' };
  if (new Date(parsed.data.endsAt).getTime() <= new Date(parsed.data.startsAt).getTime()) {
    return { ok: false, message: null, error: "Event end time must be after its start time." };
  }

  const supabase = await createClient();
  const { data: loc } = await supabase
    .from("business_locations")
    .select("id,business_id,businesses(owner_id,moderation_status),moderation_status")
    .eq("id", parsed.data.hostLocationId).single();

  if (!loc) return { ok: false, message: null, error: "Host location not found." };
  const biz = (loc as any).businesses;
  if (!biz || biz.owner_id !== user.id) return { ok: false, message: null, error: "You don't own this location." };
  if (biz.moderation_status !== "approved" || loc.moderation_status !== "approved") {
    return { ok: false, message: null, error: "The host location must be approved before hosting events." };
  }

  const baseSlug = slugify(parsed.data.name);
  let slug = baseSlug;
  for (let n = 1; n < 100; n++) {
    const { data: existing } = await supabase.from("events").select("id").eq("slug", slug).maybeSingle();
    if (!existing) break;
    slug = `${baseSlug}-${n}`;
  }

  const { data: ev, error: evErr } = await supabase.from("events").insert({
    slug, organizer_id: user.id, host_business_location_id: parsed.data.hostLocationId,
    category_id: parsed.data.categoryId, name: parsed.data.name,
    description: parsed.data.description || null,
    venue_name: parsed.data.venueName, address_line1: parsed.data.addressLine1 || null,
    city: parsed.data.city || null, state_region: parsed.data.stateRegion || null,
    country_code: parsed.data.countryCode || null,
    latitude: parsed.data.latitude ?? null, longitude: parsed.data.longitude ?? null,
    starts_at: new Date(parsed.data.startsAt).toISOString(), ends_at: new Date(parsed.data.endsAt).toISOString(),
    organizer_name: parsed.data.organizerName || null,
    organizer_contact: parsed.data.organizerContact || null,
    ticket_url: parsed.data.ticketUrl || null,
    registration_url: parsed.data.registrationUrl || null,
  }).select("id,slug").single();

  if (evErr || !ev) return { ok: false, message: null, error: evErr?.message || "Failed to create event." };
  revalidatePath("/dashboard/events");
  revalidatePath("/events");
  return { ok: true, error: null, message: `Event submitted for review: ${ev.slug}` };
}