import Link from "next/link";
import { MapPin } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function LocationsBlock({ businessId, primaryId }: { businessId: string; primaryId: string | null }) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_locations").select("id,name,city,state_region,address_line1,is_primary")
    .eq("business_id", businessId);
  if (error || !data) return null;
  const others = (data as any[]).filter((l) => l.id !== primaryId && !l.is_primary);
  if (!others.length) return null;
  return (
    <section aria-label="More locations">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">More locations</h2>
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
        {others.map((l) => (
          <Link key={l.id} href={`/location/${l.id}`}>
            <Card className="flex items-start gap-2 p-3 transition-shadow hover:shadow-md">
              <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name ?? l.city}</p>
                <p className="text-xs text-navy-600">{[l.address_line1, l.city, l.state_region].filter(Boolean).join(", ")}</p>
              </div>
            </Card>
          </Link>
        ))}
      </div>
    </section>
  );
}