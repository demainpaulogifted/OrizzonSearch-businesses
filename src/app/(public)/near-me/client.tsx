"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { MapPin, Navigation, Search } from "lucide-react";
import { Button, Card } from "@/components/ui";

const CITY_LINKS = [
  { href: "/discover/port-harcourt", label: "Businesses in Port Harcourt" },
  { href: "/discover/enugu", label: "Businesses in Enugu" },
  { href: "/discover/nigeria", label: "Business directory Nigeria" },
  { href: "/locations", label: "Browse all cities" },
  { href: "/discover", label: "Discover worldwide" },
];

export function NearMeClient() {
  const router = useRouter();
  function useMyLocation() {
    if (!navigator.geolocation) { alert("Location is not available on this device."); return; }
    navigator.geolocation.getCurrentPosition(
      (p) => router.push(`/search?nearMeLat=${p.coords.latitude}&nearMeLng=${p.coords.longitude}&radiusKm=10`),
      () => alert("Location permission denied. You can search by city instead.")
    );
  }
  return (
    <main className="mx-auto max-w-3xl px-4 py-10">
      <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">Businesses near me</h1>
      <p className="mt-2 text-sm leading-6 text-navy-600">
        Find businesses near me right now. OrizzonSearch uses your device location - only with your permission - to
        show the closest published businesses with ratings, reviews, opening hours, phone numbers and directions.
      </p>
      <Card className="mt-6 p-6 text-center">
        <div className="flex flex-wrap items-center justify-center gap-3">
          <Button onClick={useMyLocation}><Navigation className="size-4" /> Use my location</Button>
          <Link href="/search"><Button variant="outline"><Search className="size-4" /> Search by city instead</Button></Link>
        </div>
        <p className="mt-3 text-xs text-navy-600">
          Your browser asks permission first. Coordinates are used only to rank nearby results - never stored or tracked.
        </p>
      </Card>
      <section className="mt-8">
        <h2 className="text-lg font-extrabold text-navy-900">How near-me search works</h2>
        <ol className="mt-3 list-decimal space-y-2 pl-5 text-sm leading-6 text-navy-700">
          <li>Allow location access. Your device shares coordinates with your permission.</li>
          <li>OrizzonSearch computes the distance to every published business location and filters by your chosen radius (1 to 50 km).</li>
          <li>Results are ranked by distance, then verification and reviews - with one-tap call, directions and website actions.</li>
        </ol>
      </section>
      <section className="mt-8">
        <h2 className="flex items-center gap-2 text-lg font-extrabold text-navy-900"><MapPin className="size-5 text-primary-600" /> Browse businesses by city</h2>
        <p className="mt-2 text-sm text-navy-600">Prefer not to share location? Browse the business directory by city and country:</p>
        <div className="mt-3 flex flex-wrap gap-2">
          {CITY_LINKS.map((c) => (
            <Link key={c.href} href={c.href} className="rounded-full bg-soft px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-primary-50">{c.label}</Link>
          ))}
        </div>
      </section>
      <section className="mt-8 space-y-4">
        <h2 className="text-lg font-extrabold text-navy-900">Frequently asked questions</h2>
        <div>
          <h3 className="text-sm font-bold text-navy-900">How do I find businesses near me?</h3>
          <p className="mt-1 text-sm leading-6 text-navy-700">Allow location access on this page and OrizzonSearch ranks published businesses by distance from you, with ratings, reviews, opening hours and directions. You can also search by city name without sharing location.</p>
        </div>
        <div>
          <h3 className="text-sm font-bold text-navy-900">Does OrizzonSearch track my location?</h3>
          <p className="mt-1 text-sm leading-6 text-navy-700">No. Your browser asks permission each time, coordinates are used only to rank nearby results, and you can deny access and browse city pages instead.</p>
        </div>
        <div>
          <h3 className="text-sm font-bold text-navy-900">Why are results different from Google Maps?</h3>
          <p className="mt-1 text-sm leading-6 text-navy-700">OrizzonSearch is an independent business directory. Results come from published, approved listings on the platform, ranked by distance, verification and reviews.</p>
        </div>
      </section>
      <section className="mt-8 rounded-xl border border-line bg-soft p-4">
        <h2 className="text-sm font-extrabold text-navy-900">Own a business?</h2>
        <p className="mt-1 text-sm text-navy-600">Near-me ranking rewards complete, active profiles. Add real photos, keep hours current and collect reviews.</p>
        <div className="mt-3 flex flex-wrap gap-2">
          <Link href="/dashboard/businesses" className="text-sm font-bold text-primary-700 hover:text-brand-700">Add your business</Link>
          <Link href="/guides/business-near-me" className="text-sm font-bold text-primary-700 hover:text-brand-700">How local ranking works</Link>
        </div>
      </section>
    </main>
  );
}
