import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { Star, BadgeCheck, MapPin, Trophy } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, SectionHeader, buttonClasses } from "@/components/ui";

export const metadata: Metadata = { title: "Top Businesses" };

export default async function TopBusinessesPage() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select(`
      id, name, slug, tagline, logo_url, cover_image_url, verification_status,
      business_categories(name),
      primary_location:business_locations!inner(city, country_code),
      reviews(moderation_status, rating)
    `)
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved")
    .order("verification_status", { ascending: false })
    .limit(24);

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Top Businesses" subtitle="Verified and highest-rated businesses" icon={<Trophy className="size-5 text-primary-600 md:size-6" />} />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-4">
        {(data ?? []).map((b) => {
          const loc = (b.primary_location as any[])[0];
          const cat = (b.business_categories as { name?: string } | null)?.name;
          const reviews = (b.reviews as any[]).filter((r: any) => r.moderation_status === "approved");
          const rating = reviews.length ? reviews.reduce((a: number, r: any) => a + r.rating, 0) / reviews.length : 0;
          return (
            <Link key={b.id} href={`/biz/${b.slug}`} className="group">
              <Card className="overflow-hidden rounded-2xl shadow-sm transition-shadow hover:shadow-lg">
                <div className="relative h-40 md:h-44">
                  {b.cover_image_url || b.logo_url ? (
                    <Image src={b.cover_image_url || b.logo_url} alt={b.name} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
                  ) : (
                    <div className="grid h-full place-items-center bg-soft text-xs text-navy-600">No image</div>
                  )}
                  {b.verification_status === "verified" && (
                    <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2 py-1 text-[11px] font-bold text-white">
                      Top Rated <Star className="size-4 fill-accent-400 text-accent-400" />
                    </span>
                  )}
                </div>
                <div className="p-4">
                  <div className="flex items-start justify-between gap-1">
                    <h3 className="line-clamp-1 text-base font-extrabold text-navy-900 group-hover:text-brand-700 md:text-lg">{b.name}</h3>
                    {b.verification_status === "verified" && <BadgeCheck className="size-4 shrink-0 text-brand-600" />}
                  </div>
                  {rating > 0 && (
                    <p className="mt-1 flex items-center gap-1 text-sm text-navy-600">
                      <Star className="size-4 fill-accent-400 text-accent-400" />
                      <span className="font-bold text-amber-600">{rating.toFixed(1)}</span>
                      ({reviews.length} reviews)
                    </p>
                  )}
                  {loc && (
                    <p className="mt-1 flex items-center gap-1 text-sm text-navy-600">
                      <MapPin className="size-4 text-primary-600" /> {[loc.city, loc.country_code].filter(Boolean).join(", ")}
                    </p>
                  )}
                </div>
              </Card>
            </Link>
          );
        })}
      </div>
      {(!data || data.length === 0) && (
        <Card className="p-8 text-center">
          <p className="text-sm text-navy-600">No top businesses yet. Publish businesses in Supabase to see them here.</p>
        </Card>
      )}
    </div>
  );
}