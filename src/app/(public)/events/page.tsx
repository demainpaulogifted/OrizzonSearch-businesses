import type { Metadata } from "next";
import Link from "next/link";
import { CalendarDays, MapPin } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export const metadata: Metadata = { alternates: { canonical: "/events" }, title: "Events", description: "Discover upcoming business, community and entertainment events near you." };
export default async function EventsPage({ searchParams }: { searchParams: Promise<{ q?: string; country?: string }> }) {
  const filters = await searchParams;
  const db = (await createClient()) as any;
  let query = db.from("events").select("id,slug,name,description,image_url,venue_name,city,state_region,country_code,starts_at,ends_at,event_categories(name)")
    .eq("moderation_status", "approved").gte("ends_at", new Date().toISOString()).order("starts_at", { ascending: true }).limit(100);
  const term = (filters.q || "").trim();
  const safeTerm = term.replace(/[^\p{L}\p{N}\s\-']/gu, " ").trim();
  if (safeTerm) query = query.ilike("name", `%${safeTerm}%`);
  const country = (filters.country || "").trim().toUpperCase();
  if (/^[A-Z]{2}$/.test(country)) query = query.eq("country_code", country);
  const [{ data: events, error }, { data: categories }] = await Promise.all([
    query,
    db.from("event_categories").select("id,name,slug").eq("is_active", true).order("sort_order"),
  ]);
  return <div className="mx-auto max-w-6xl space-y-6 px-4 py-8 lg:px-6">
    <div><p className="text-sm font-semibold text-primary-700">OrizzonSearch</p><h1 className="mt-1 text-3xl font-extrabold text-navy-900">Discover events</h1><p className="mt-2 text-sm text-navy-600">Upcoming events hosted by local businesses - see what is happening near you.</p></div>
    <form className="grid gap-2 rounded-xl border border-line bg-white p-4 md:grid-cols-[1fr_220px_auto]">
      <input name="q" defaultValue={term} placeholder="Search events, cities or venues" className="rounded-lg border border-line px-3 py-2 text-sm" />
      <input name="country" defaultValue={country} placeholder="Country code (e.g. NG)" maxLength={2} className="rounded-lg border border-line px-3 py-2 text-sm" />
      <button className="rounded-lg bg-brand-600 px-5 py-2 text-sm font-semibold text-white">Search events</button>
    </form>
    <div className="flex flex-wrap gap-2">{(categories ?? []).map((c: any) => <span key={c.id} className="rounded-full border border-line bg-white px-3 py-1 text-xs text-navy-700">{c.name}</span>)}</div>
    {error && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-700">Unable to load events: {error.message}</p>}
    <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{(events ?? []).map((event: any) => <Card key={event.id} className="overflow-hidden">
      {event.image_url ? <img src={event.image_url} alt="" className="h-44 w-full object-cover" /> : <div className="grid h-44 place-items-center bg-soft"><CalendarDays className="size-10 text-primary-600" /></div>}
      <div className="space-y-2 p-4"><p className="text-xs font-semibold text-primary-700">{event.event_categories?.name}</p><h2 className="line-clamp-2 text-lg font-extrabold text-navy-900">{event.name}</h2>
        <p className="text-xs text-navy-600">{new Date(event.starts_at).toLocaleString([], { dateStyle: "medium", timeStyle: "short" })}</p>
        <p className="flex items-center gap-1 text-xs text-navy-600"><MapPin className="size-3" /> {[event.venue_name,event.city,event.state_region,event.country_code].filter(Boolean).join(", ")}</p>
        {event.description && <p className="line-clamp-2 text-sm text-navy-700">{event.description}</p>}
        <Link href={`/event/${event.slug}`} className="inline-flex text-sm font-bold text-primary-700">View event </Link>
      </div></Card>)}</div>
    {!events?.length && !error && <Card className="p-10 text-center text-sm text-navy-600">No upcoming events match this search. Try another search or check back soon.</Card>}
  </div>;
}