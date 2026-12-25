import Link from "next/link";
import { MapPin, Navigation } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";
import { BusinessMap, type MapPoint } from "@/components/map/business-map";

export async function LocationsBlock({ businessId, primaryId }: { businessId: string; primaryId: string | null }) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_locations")
    .select("id,name,city,state_region,address_line1,postal_code,country_code,latitude,longitude,is_primary,country:countries(name)")
    .eq("business_id", businessId);
  if (error || !data) return null;
  const rows = data as any[];
  const others = rows.filter((l) => l.id !== primaryId && !l.is_primary);
  if (!others.length) return null;

  const fmt = (l: any) =>
    [l.address_line1, l.city, [l.state_region, l.postal_code].filter(Boolean).join(" "), l.country?.name ?? l.country_code]
      .filter(Boolean).join(", ");

  const points: MapPoint[] = rows
    .filter((l) => l.latitude != null && l.longitude != null)
    .map((l) => ({
      id: l.id, name: l.name ?? l.city ?? "Branch", slug: l.id,
      href: `/location/${l.id}`, lat: l.latitude, lng: l.longitude, address: fmt(l),
    }));

  return (
    <section aria-label="More locations" className="space-y-3">
      <h2 className="text-sm font-extrabold text-navy-900">More locations</h2>
      {points.length > 0 && (
        <div className="h-64 overflow-hidden rounded-xl border border-line">
          <BusinessMap points={points} />
        </div>
      )}
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
        {others.map((l) => (
          <Card key={l.id} className="p-3">
            <Link href={`/location/${l.id}`} className="flex items-start gap-2 hover:underline">
              <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name ?? l.city}</p>
                <p className="text-xs text-navy-600">{fmt(l)}</p>
              </div>
            </Link>
            {l.latitude != null && l.longitude != null && (
              <a
                href={`https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}`}
                target="_blank" rel="noopener noreferrer"
                className="mt-2 inline-flex items-center gap-1 text-xs font-semibold text-primary-700 hover:underline"
              >
                <Navigation className="size-3" /> Directions
              </a>
            )}
          </Card>
        ))}
      </div>
    </section>
  );
}