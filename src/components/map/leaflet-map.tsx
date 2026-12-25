"use client";

import { useEffect, useMemo, useState } from "react";
import { MapContainer, Marker, Popup, TileLayer, useMap } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import type { MapPoint } from "./business-map";

// Override with your own provider as traffic grows (MapTiler, Geoapify, Thunderforest...).
export const MAP_TILE_URL =
  process.env.NEXT_PUBLIC_MAP_TILE_URL ??
  "https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png";
export const MAP_TILE_ATTRIBUTION =
  process.env.NEXT_PUBLIC_MAP_ATTRIBUTION ??
  '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors &copy; <a href="https://carto.com/attributions">CARTO</a>';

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

function FitBounds({ points }: { points: MapPoint[] }) {
  const map = useMap();
  useEffect(() => {
    if (points.length < 2) return;
    const bounds = L.latLngBounds(points.map((p) => [p.lat, p.lng] as [number, number]));
    map.fitBounds(bounds, { padding: [40, 40], maxZoom: 15 });
  }, [points, map]);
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
    if (points.length === 0) return [20, 0]; // world view
    return [points[0].lat, points[0].lng];
  }, [points]);

  if (!mounted) return <div className={className} />;

  return (
    <MapContainer
      center={center}
      zoom={points.length === 1 ? 16 : points.length ? 12 : 2}
      className={className ?? "h-full w-full"}
      scrollWheelZoom
      worldCopyJump
    >
      <TileLayer attribution={MAP_TILE_ATTRIBUTION} url={MAP_TILE_URL} maxZoom={19} />
      {points.map((p) => (
        <Marker
          key={p.id}
          position={[p.lat, p.lng]}
          icon={icon(p.sponsored ? "#7c3aed" : p.verified ? "#2563eb" : "#64748b")}
          eventHandlers={{ click: () => onSelect?.(p.slug) }}
        >
          <Popup>
            {p.slug ? (
              <a href={p.href ?? `/${p.slug}`} className="font-semibold text-primary-700">{p.name}</a>
            ) : (
              <span className="font-semibold">{p.name}</span>
            )}
            {p.address && <div className="mt-0.5 max-w-[220px] text-xs">{p.address}</div>}
          </Popup>
        </Marker>
      ))}
      <FitBounds points={points} />
      <Focuser focus={focus} points={points} />
    </MapContainer>
  );
}