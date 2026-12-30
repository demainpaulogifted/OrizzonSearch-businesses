import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { DiscoverMap } from "@/components/map/discover-map";

export const metadata: Metadata = { title: "Discover businesses on the map", alternates: { canonical: "/map" } };

export default async function MapPage() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select("id,name,slug,verification_status,category:business_categories(name),primary_location:business_locations!inner(latitude,longitude,city)")
    .eq("publication_status", "published").eq("moderation_status", "approved")
    .eq("primary_location.is_primary", true).limit(200);
  const businesses = ((data ?? []) as any[])
    .filter((b) => b.primary_location?.[0]?.latitude != null)
    .map((b) => ({
      id: b.id, name: b.name, slug: b.slug,
      lat: b.primary_location[0].latitude, lng: b.primary_location[0].longitude,
      city: b.primary_location[0].city ?? null,
      category: b.category?.name ?? null,
      verified: b.verification_status === "verified",
    }));
  return (
    <div className="mx-auto max-w-7xl px-4 py-6 lg:px-6">
      <h1 className="text-xl font-extrabold text-navy-900">Discover on the map</h1>
      <p className="mb-4 text-sm text-navy-600">Select a business to focus its marker.</p>
      <DiscoverMap businesses={businesses} />
    </div>
  );
}