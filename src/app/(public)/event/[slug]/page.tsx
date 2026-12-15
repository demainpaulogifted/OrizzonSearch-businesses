import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import { Calendar, ExternalLink, MapPin, Ticket, User } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, buttonClasses } from "@/components/ui";
import { siteUrl } from "@/lib/seo";

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: e } = await supabase.from("events")
    .select("name,description,city,country_code").eq("slug", slug).maybeSingle();
  if (!e) return { title: "Event not found" };
  return {
    title: `${e.name} | OrizzonSearch Business Events`,
    description: e.description ?? "Event on OrizzonSearch Business",
    alternates: { canonical: `/event/${slug}` },
    openGraph: { title: e.name, description: e.description ?? undefined, type: "website" },
  };
}

export default async function EventPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: e } = await supabase.from("events").select(`
    *,
    category:event_categories(name),
    host_location:business_locations(name, city, country_code, latitude, longitude),
    host_business:businesses(name, slug)
  `).eq("slug", slug).eq("moderation_status", "approved").maybeSingle();

  if (!e) notFound();
  const starts = new Date(e.starts_at);
  const ends = new Date(e.ends_at);

  return (
    <div className="mx-auto max-w-4xl px-4 py-8 lg:px-6">
      <div className="mb-3 text-xs text-navy-600">
        <Link href="/" className="hover:text-brand-700">Home</Link>
        <span className="mx-1">/</span>
        <Link href="/events" className="hover:text-brand-700">Events</Link>
        <span className="mx-1">/</span>
        <span className="text-navy-900">{e.name}</span>
      </div>

      <div className="relative h-56 overflow-hidden rounded-xl bg-gradient-to-br from-brand-600 to-primary-600 md:h-80">
        {e.image_url && <Image src={e.image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 896px" />}
      </div>

      <div className="mt-6 grid gap-6 md:grid-cols-[1fr_280px]">
        <div>
          <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{e.name}</h1>
          {e.category && <p className="mt-1 text-sm text-primary-700 font-semibold">{e.category.name}</p>}
          {e.description && <p className="mt-4 whitespace-pre-line text-sm leading-6 text-navy-700">{e.description}</p>}
        </div>
        <Card className="h-fit p-5">
          <p className="mb-3 text-sm font-extrabold text-navy-900">Details</p>
          <div className="space-y-3 text-sm">
            <div className="flex items-start gap-2">
              <Calendar className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="font-semibold text-navy-900">{starts.toLocaleDateString("en", { weekday: "long", month: "long", day: "numeric", year: "numeric" })}</p>
                <p className="text-xs text-navy-600">
                  {starts.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })} - {ends.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                </p>
              </div>
            </div>
            {e.venue_name && (
              <div className="flex items-start gap-2">
                <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <div>
                  <p className="font-semibold text-navy-900">{e.venue_name}</p>
                  <p className="text-xs text-navy-600">{[e.address_line1, e.city, e.state_region, e.country_code].filter(Boolean).join(", ")}</p>
                </div>
              </div>
            )}
            {e.organizer_name && (
              <div className="flex items-start gap-2">
                <User className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <p className="text-navy-900">{e.organizer_name}</p>
              </div>
            )}
          </div>
          <div className="mt-4 space-y-2">
            {e.ticket_url && (
              <a href={e.ticket_url} target="_blank" rel="noopener" className={buttonClasses("primary", "md", "w-full")}>
                <Ticket className="size-4" /> Get tickets
              </a>
            )}
            {e.registration_url && (
              <a href={e.registration_url} target="_blank" rel="noopener" className={buttonClasses("brand", "md", "w-full")}>
                <ExternalLink className="size-4" /> Register
              </a>
            )}
          </div>
          {(e.host_location as any) && (
            <div className="mt-4 border-t border-line pt-3">
              <p className="mb-1 text-xs font-bold uppercase text-navy-600">Hosted by</p>
              <Link href={`/biz/${(e.host_business as any)?.slug}`} className="text-sm font-semibold text-primary-700">
                {(e.host_business as any)?.name} â€” {(e.host_location as any).city}
              </Link>
            </div>
          )}
        </Card>
      </div>
    </div>
  );
}