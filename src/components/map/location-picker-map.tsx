"use client";

import { useEffect, useRef, useState } from "react";
import { MapContainer, Marker, TileLayer, useMap, useMapEvents } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import { LocateFixed, Loader2 } from "lucide-react";
import { MAP_TILE_URL, MAP_TILE_ATTRIBUTION } from "./leaflet-map";

const pin = L.divIcon({
  className: "",
  html: `<div style="width:30px;height:30px;border-radius:50% 50% 50% 4px;background:#2563eb;border:3px solid #fff;box-shadow:0 2px 8px rgba(0,0,0,.35);transform:rotate(-45deg)"></div>`,
  iconSize: [30, 30],
  iconAnchor: [15, 30],
});

function ClickToPlace({ onPick }: { onPick: (lat: number, lng: number) => void }) {
  useMapEvents({ click(e) { onPick(e.latlng.lat, e.latlng.lng); } });
  return null;
}

function Recenter({ lat, lng }: { lat: number | null; lng: number | null }) {
  const map = useMap();
  useEffect(() => {
    if (lat == null || lng == null) return;
    map.flyTo([lat, lng], Math.max(map.getZoom(), 16), { duration: 0.5 });
  }, [lat, lng, map]);
  return null;
}

export default function LocationPickerMap({ lat, lng, onPick, className }: {
  lat: number | null;
  lng: number | null;
  onPick: (lat: number, lng: number, source: "map" | "device") => void;
  className?: string;
}) {
  const markerRef = useRef<L.Marker | null>(null);
  const [locating, setLocating] = useState(false);

  function useMyLocation() {
    if (!navigator.geolocation) return;
    setLocating(true);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setLocating(false);
        onPick(Number(pos.coords.latitude.toFixed(6)), Number(pos.coords.longitude.toFixed(6)), "device");
      },
      () => setLocating(false),
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  return (
    <div className={"relative overflow-hidden rounded-xl border border-line " + (className ?? "h-72")}>
      <MapContainer
        center={lat != null && lng != null ? [lat, lng] : [20, 0]}
        zoom={lat != null && lng != null ? 16 : 2}
        className="h-full w-full"
        scrollWheelZoom
        worldCopyJump
      >
        <TileLayer attribution={MAP_TILE_ATTRIBUTION} url={MAP_TILE_URL} maxZoom={19} />
        <ClickToPlace onPick={(a, b) => onPick(Number(a.toFixed(6)), Number(b.toFixed(6)), "map")} />
        {lat != null && lng != null && (
          <Marker
            draggable
            ref={markerRef}
            position={[lat, lng]}
            icon={pin}
            eventHandlers={{
              dragend: () => {
                const m = markerRef.current;
                if (!m) return;
                const p = m.getLatLng();
                onPick(Number(p.lat.toFixed(6)), Number(p.lng.toFixed(6)), "map");
              },
            }}
          />
        )}
        <Recenter lat={lat} lng={lng} />
      </MapContainer>
      <button
        type="button"
        onClick={useMyLocation}
        className="absolute right-2 top-2 z-[1000] inline-flex items-center gap-1.5 rounded-lg bg-white px-3 py-2 text-xs font-semibold text-navy-900 shadow-md ring-1 ring-line hover:bg-soft"
      >
        {locating ? <Loader2 className="size-3.5 animate-spin" /> : <LocateFixed className="size-3.5 text-primary-600" />}
        {locating ? "Locating..." : "Use my location"}
      </button>
      <div className="pointer-events-none absolute bottom-2 left-2 z-[1000] rounded-md bg-white/95 px-2 py-1 text-[11px] font-medium text-navy-700 shadow ring-1 ring-line">
        {lat != null && lng != null
          ? `${lat.toFixed(6)}, ${lng.toFixed(6)} - drag the pin to your exact entrance`
          : "Tap the map to drop your business pin"}
      </div>
    </div>
  );
}