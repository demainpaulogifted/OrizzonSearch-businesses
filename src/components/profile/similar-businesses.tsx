import Image from "next/image";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function SimilarBusinesses({
  businessId, categorySlug, categoryName,
}: { businessId: string; categorySlug: string | null; categoryName: string | null }) {
  if (!categorySlug) return null;
  const supabase = await createClient();
  const { data: rows } = await supabase
    .from("businesses")
    .select("name,slug,cover_image_url,logo_url,category:business_categories!inner(name,slug),locations:business_locations(city,state_region,is_primary)")
    .eq("category.slug", categorySlug)
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .neq("id", businessId)
    .limit(3);
  const items = (rows ?? []) as any[];
  if (!items.length) return null;
  return (
    <section aria-label="Similar businesses" className="mt-8">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">Similar businesses</h2>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        {items.map((r) => {
          const loc = ((r.locations as any[]) ?? []).find((l) => l.is_primary) ?? ((r.locations as any[]) ?? [])[0];
          const place = loc ? [loc.city, loc.state_region].filter(Boolean).join(", ") : null;
          return (
            <Link key={r.slug} href={`/${r.slug}`}>
              <Card className="overflow-hidden transition-shadow hover:shadow-md">
                <div className="relative h-28 bg-navy-900">
                  {r.cover_image_url && <Image src={r.cover_image_url} alt={r.name} fill className="object-cover" sizes="(max-width:640px) 100vw, 25vw" />}
                </div>
                <div className="p-3">
                  <p className="line-clamp-1 text-sm font-bold text-navy-900">{r.name}</p>
                  <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{categoryName}{place ? " \u00B7 " + place : ""}</p>
                </div>
              </Card>
            </Link>
          );
        })}
      </div>
    </section>
  );
}