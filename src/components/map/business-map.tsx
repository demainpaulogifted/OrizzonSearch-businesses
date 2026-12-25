"use client";

import dynamic from "next/dynamic";
import { MapPin } from "lucide-react";

type MapPoint = {
  id: string;
  name: string;
  slug: string;
  lat: number;
  lng: number;
  verified?: boolean;
  sponsored?: boolean;
  address?: string | null;
  href?: string; // overrides the default /{slug} popup link (used for /location/{id})
};

const LeafletMap = dynamic(() => import("./leaflet-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-full place-items-center bg-soft">
      <MapPin className="size-6 text-primary-600" />
      <p className="mt-2 text-xs text-navy-600">Loading map...</p>
    </div>
  ),
});

export function BusinessMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  return (
    <LeafletMap points={points} focus={focus} onSelect={onSelect} className={className} />
  );
}

export type { MapPoint };