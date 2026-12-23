"use client";

import { useState } from "react";
import { Globe, MessageCircle, Navigation, Phone, Share2 } from "lucide-react";

export function MobileActionBar({
  name, phone, website, whatsapp, lat, lng,
}: { name: string; phone: string | null; website: string | null; whatsapp: string | null; lat: number | null; lng: number | null }) {
  const [copied, setCopied] = useState(false);
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  const directions = lat != null && lng != null
    ? `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`
    : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(name)}`;
  const share = async () => {
    const url = window.location.href;
    if (navigator.share) { try { await navigator.share({ title: name, url }); } catch {} }
    else { try { await navigator.clipboard.writeText(url); setCopied(true); setTimeout(() => setCopied(false), 2000); } catch {} }
  };
  const iconBtn = "flex size-11 shrink-0 items-center justify-center rounded-xl border border-line bg-white text-navy-700";
  return (
    <div className="fixed inset-x-0 bottom-0 z-40 border-t border-line bg-white/95 pb-[env(safe-area-inset-bottom)] backdrop-blur lg:hidden">
      <div className="mx-auto flex max-w-7xl items-center gap-2 px-4 py-2.5">
        {phone && (
          <a href={`tel:${phone.replace(/[^\d+]/g, "")}`} className="flex flex-1 items-center justify-center gap-1.5 rounded-xl bg-primary-600 px-4 py-2.5 text-sm font-bold text-white">
            <Phone className="size-4" /> Call
          </a>
        )}
        {website && (
          <a href={website} target="_blank" rel="noopener noreferrer" className="flex flex-1 items-center justify-center gap-1.5 rounded-xl border border-line bg-white px-4 py-2.5 text-sm font-bold text-navy-900">
            <Globe className="size-4" /> Website
          </a>
        )}
        {wa && <a href={`https://wa.me/${wa}`} target="_blank" rel="noopener noreferrer" aria-label="WhatsApp" className={iconBtn}><MessageCircle className="size-4 text-emerald-600" /></a>}
        <a href={directions} target="_blank" rel="noopener noreferrer" aria-label="Directions" className={iconBtn}><Navigation className="size-4" /></a>
        <button type="button" onClick={share} aria-label="Share" className={iconBtn}><Share2 className="size-4" /></button>
      </div>
      {copied && <p className="pb-2 text-center text-xs font-semibold text-emerald-700">Link copied</p>}
    </div>
  );
}