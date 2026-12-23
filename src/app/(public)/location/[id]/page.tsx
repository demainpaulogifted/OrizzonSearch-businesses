import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { MapPin, ArrowLeft } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, buttonClasses } from "@/components/ui";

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
    .select("id,name,address_line1,city,state_region,country_code,postal_code,latitude,longitude,business:businesses(id,name,slug)")
    .eq("id", id).maybeSingle();
  if (!loc) notFound();
  const l = loc as any;
  const b = l.business;
  const address = [l.address_line1, l.city, l.state_region, l.country_code].filter(Boolean).join(", ");
  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      {b && <Link href={`/${b.slug}`} className="inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"><ArrowLeft className="size-3" /> {b.name}</Link>}
      <h1 className="mt-2 text-2xl font-extrabold text-navy-900">{l.name ?? l.city}</h1>
      <p className="mt-1 flex items-start gap-2 text-sm text-navy-600"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}</p>
      {l.latitude != null && l.longitude != null && (
        <Card className="mt-4 overflow-hidden">
          <div className="h-72">
            <iframe title={`Map of ${l.name ?? l.city}`} width="100%" height="100%" style={{ border: 0 }} loading="lazy"
              src={`https://www.openstreetmap.org/export/embed.html?bbox=${l.longitude - 0.01},${l.latitude - 0.01},${l.longitude + 0.01},${l.latitude + 0.01}&layer=mapnik&marker=${l.latitude},${l.longitude}`} />
          </div>
          <div className="p-3">
            <a href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm")}>Get directions</a>
          </div>
        </Card>
      )}
    </div>
  );
}