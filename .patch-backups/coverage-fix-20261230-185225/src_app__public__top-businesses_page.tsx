import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { Star, BadgeCheck, MapPin, Trophy } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, SectionHeader, buttonClasses } from "@/components/ui";
import { BusinessCard, regionName } from "@/components/business/business-card";
import { cardPhoto } from "@/lib/business/card-photo";

export const metadata: Metadata = { title: "Top Rated & Verified Businesses", description: "Browse top rated and verified businesses on OrizzonSearch. Compare ratings, read customer reviews, view photos, opening hours, phone numbers and directions." };

export default async function TopBusinessesPage() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select(`
      id, name, slug, tagline, logo_url, cover_image_url, verification_status, created_at,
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
          const rating = reviews.length ? reviews.reduce((a: number, r: any) => a + r.rating, 0) / reviews.length : 0.1;
          return (
            <BusinessCard
              key={b.id}
              name={b.name}
              slug={b.slug}
              photo={cardPhoto(b.logo_url, b.cover_image_url, (b as any).created_at)}
              rating={rating}
              reviews={reviews.length}
              location={loc ? [loc.city, regionName(loc.country_code)].filter(Boolean).join(", ") : null}
              topRated={b.verification_status === "verified"}
              verified={b.verification_status === "verified"}
            />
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