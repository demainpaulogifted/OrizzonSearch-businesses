import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { Calendar, MapPin } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, SectionHeader, ButtonLink } from "@/components/ui";

export const metadata: Metadata = { title: "Events" };

export default async function EventsPage({ searchParams }: { searchParams: Promise<{ category?: string; city?: string }> }) {
  const sp = await searchParams;
  const supabase = await createClient();

  const { data: cats } = await supabase.from("event_categories").select("*").eq("is_active", true).order("sort_order");

  let query = supabase
    .from("events")
    .select("id,slug,name,starts_at,ends_at,image_url,city,country_code,venue_name,event_categories(name)")
    .eq("moderation_status", "approved")
    .gte("ends_at", new Date(Date.now() - 86400000).toISOString())
    .order("starts_at");

  if (sp.category) query = query.eq("category_id", sp.category);
  if (sp.city) query = query.ilike("city", `%${sp.city}%`);
  const { data: events } = await query.limit(24);

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Events" subtitle="Discover conferences, workshops and experiences near you" />

      <div className="mb-6 flex flex-wrap gap-2">
        <Link href="/events" className="rounded-full border border-line bg-white px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-soft">All categories</Link>
        {(cats ?? []).map((c) => (
          <Link key={c.id} href={`/events?category=${c.id}`}
            className="rounded-full border border-line bg-white px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-soft">
            {c.name}
          </Link>
        ))}
      </div>

      {(!events || events.length === 0) ? (
        <Card className="p-10 text-center">
          <p className="text-sm text-navy-600">No approved events yet. Create your first event in the business workspace.</p>
          <ButtonLink href="/dashboard/events/new" className="mt-4 inline-flex">Create an event</ButtonLink>
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
          {events.map((e: any) => {
            const starts = new Date(e.starts_at);
            return (
              <Link key={e.id} href={`/event/${e.slug}`} className="group">
                <Card className="overflow-hidden">
                  <div className="relative h-40 bg-gradient-to-br from-brand-600 to-primary-600">
                    {e.image_url && <Image src={e.image_url} alt="" fill className="object-cover" sizes="(max-width:768px) 100vw, 33vw" />}
                    <div className="absolute left-3 top-3 rounded-lg bg-white px-2 py-1 text-center">
                      <p className="text-[10px] font-bold uppercase text-navy-600">{starts.toLocaleString("en", { month: "short" })}</p>
                      <p className="text-lg font-black text-primary-700 leading-none">{starts.getDate()}</p>
                    </div>
                  </div>
                  <div className="p-4">
                    <p className="line-clamp-2 text-base font-extrabold text-navy-900 group-hover:text-brand-700">{e.name}</p>
                    {e.event_categories && (
                      <span className="mt-1 inline-block rounded-full bg-primary-50 px-2 py-0.5 text-[11px] font-semibold text-primary-700">
                        {e.event_categories.name}
                      </span>
                    )}
                    <p className="mt-2 flex items-center gap-1 text-xs text-navy-600">
                      <Calendar className="size-3.5 text-brand-600" />
                      {starts.toLocaleDateString()} at {starts.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                    </p>
                    {(e.venue_name || e.city) && (
                      <p className="mt-1 flex items-center gap-1 text-xs text-navy-600">
                        <MapPin className="size-3.5 text-brand-600" /> {e.venue_name || e.city}
                      </p>
                    )}
                  </div>
                </Card>
              </Link>
            );
          })}
        </div>
      )}
    </div>
  );
}