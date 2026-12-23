"use client";
import { useEffect } from "react";

export function ClickTracker({ businessId }: { businessId: string }) {
  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      const a = (e.target as HTMLElement).closest?.("a");
      if (!a) return;
      const href = a.getAttribute("href") ?? "";
      let type: string | null = null;
      if (href.startsWith("tel:")) type = "call";
      else if (href.includes("wa.me")) type = "whatsapp";
      else if (href.includes("google.com/maps")) type = "directions";
      else if (/^https?:\/\//.test(href) && !href.includes(window.location.host)) type = "website";
      if (!type) return;
      fetch("/api/track", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ businessId, type, referrer: document.referrer }),
        keepalive: true,
      }).catch(() => {});
    };
    document.addEventListener("click", onClick);
    return () => document.removeEventListener("click", onClick);
  }, [businessId]);
  return null;
}