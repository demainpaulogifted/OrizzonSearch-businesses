"use client";

import dynamic from "next/dynamic";
import { MapPin } from "lucide-react";

const LocationPickerMap = dynamic(() => import("./location-picker-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-72 place-items-center rounded-xl border border-line bg-soft">
      <div className="text-center">
        <MapPin className="mx-auto size-6 text-primary-600" />
        <p className="mt-2 text-xs text-navy-600">Loading map...</p>
      </div>
    </div>
  ),
});

export function LocationPicker(props: {
  lat: number | null;
  lng: number | null;
  onPick: (lat: number, lng: number, source: "map" | "device") => void;
  className?: string;
}) {
  return <LocationPickerMap {...props} />;
}