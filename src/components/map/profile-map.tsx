"use client";

import dynamic from "next/dynamic";
import { ExternalLink, MapPin } from "lucide-react";
import { buttonClasses } from "@/components/ui";

const LeafletMap = dynamic(() => import("./leaflet-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-full place-items-center bg-soft">
      <MapPin className="size-6 animate-pulse text-primary-600" />
    </div>
  ),
});

export function ProfileMap({ lat, lng, name, address, className }: {
  lat: number | null;
  lng: number | null;
  name: string;
  address?: string | null;
  className?: string;
}) {
  if (lat == null || lng == null) {
    return (
      <div className={"flex flex-col items-start justify-center gap-2 bg-soft p-4 " + (className ?? "h-48")}>
        <p className="flex items-start gap-2 text-sm text-navy-700">
          <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
          {address || "Map pin not added yet."}
        </p>
        {address && (
          <a
            href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(address)}`}
            target="_blank" rel="noopener noreferrer"
            className={buttonClasses("outline", "sm")}
          >
            Find on Google Maps <ExternalLink className="size-3.5" />
          </a>
        )}
      </div>
    );
  }
  return (
    <div className={className ?? "h-48"}>
      <LeafletMap points={[{ id: "primary", name, slug: "", lat, lng, address: address ?? undefined }]} />
    </div>
  );
}