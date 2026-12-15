"use client";

import { useEffect, useMemo, useState } from "react";
import { MapContainer, Marker, Popup, TileLayer, useMap } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import type { MapPoint } from "./business-map";

// Leaflet icon fix for bundlers
const icon = (color: string) =>
  L.divIcon({
    className: "",
    html: `<div style="width:28px;height:28px;border-radius:50% 50% 50% 4px;background:${color};border:3px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,0.3);transform:rotate(-45deg);"></div>`,
    iconSize: [28, 28],
    iconAnchor: [14, 28],
  });

function Focuser({ focus, points }: { focus?: string | null; points: MapPoint[] }) {
  const map = useMap();
  useEffect(() => {
    if (!focus) return;
    const p = points.find((x) => x.id === focus || x.slug === focus);
    if (p) map.flyTo([p.lat, p.lng], 15, { duration: 0.6 });
  }, [focus, points, map]);
  return null;
}

export default function LeafletMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);

  const center: [number, number] = useMemo(() => {
    if (points.length === 0) return [9.082, 7.491]; // Abuja fallback
    return [points[0].lat, points[0].lng];
  }, [points]);

  if (!mounted) {
    return <div className={className} />;
  }

  return (
    <MapContainer
      center={center}
      zoom={points.length ? 13 : 5}
      className={className ?? "h-full w-full"}
      scrollWheelZoom
    >
      <TileLayer
        attribution='&copy; OpenStreetMap'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      {points.map((p) => (
        <Marker
          key={p.id}
          position={[p.lat, p.lng]}
          icon={icon(p.sponsored ? "#7c3aed" : p.verified ? "#2563eb" : "#64748b")}
          eventHandlers={{ click: () => onSelect?.(p.slug) }}
        >
          <Popup>
            <a href={`/biz/${p.slug}`} className="font-semibold text-primary-700">{p.name}</a>
          </Popup>
        </Marker>
      ))}
      <Focuser focus={focus} points={points} />
    </MapContainer>
  );
}