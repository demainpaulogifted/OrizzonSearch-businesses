import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { MapPin, ArrowLeft, ExternalLink } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, buttonClasses } from "@/components/ui";
import { ProfileMap } from "@/components/map/profile-map";

export async function generateMetadata({ params }: { params: Promise<{ id: string }> }): Promise<Metadata> {
  const { id } = await params;
  const supabase = await createClient();
  const { data } = await supabase.from("business_locations").select("name,city,business:businesses(name)").eq("id", id).maybeSingle();
  if (!data) return { title: "Location not found" };
  return { title: `${(data as any).name ?? (data as any).city} - ${(data as any).business?.name ?? ""}` };
}

export default async function LocationPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const supabase = await createClient();
  const { data: loc } = await supabase
    .from("business_locations")
    .select("id,name,address_line1,address_line2,district,city,state_region,country_code,postal_code,latitude,longitude,business:businesses(id,name,slug),country:countries(name)")
    .eq("id", id).maybeSingle();
  if (!loc) notFound();
  const l = loc as any;
  const b = l.business;
  const address = [
    l.address_line1, l.address_line2, l.district, l.city,
    [l.state_region, l.postal_code].filter(Boolean).join(" "),
    l.country?.name ?? l.country_code,
  ].filter(Boolean).join(", ");
  const hasPin = l.latitude != null && l.longitude != null;
  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      {b && <Link href={`/${b.slug}`} className="inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"><ArrowLeft className="size-3" /> {b.name}</Link>}
      <h1 className="mt-2 text-2xl font-extrabold text-navy-900">{l.name ?? l.city}</h1>
      <p className="mt-1 flex items-start gap-2 text-sm text-navy-600"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}</p>
      <Card className="mt-4 overflow-hidden">
        <ProfileMap lat={l.latitude ?? null} lng={l.longitude ?? null} name={l.name ?? l.city ?? b?.name ?? "Business location"} address={address} className="h-80" />
        {hasPin && (
          <div className="flex flex-wrap gap-2 p-3">
            <a href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm")}>Get directions</a>
            <a href={`https://www.openstreetmap.org/?mlat=${l.latitude}&mlon=${l.longitude}#map=17/${l.latitude}/${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("outline", "sm")}>Open in OpenStreetMap <ExternalLink className="size-3.5" /></a>
          </div>
        )}
      </Card>
    </div>
  );
}