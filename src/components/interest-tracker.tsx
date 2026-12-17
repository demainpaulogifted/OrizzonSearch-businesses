"use client";
import { useEffect } from "react";
export function InterestTracker({ category, city }: { category?: string | null; city?: string | null }) {
  useEffect(() => {
    try {
      const cur = (document.cookie.match(/(?:^|; )oz_interests=([^;]*)/) ?? [])[1] ?? "";
      const list = decodeURIComponent(cur).split(",").filter(Boolean);
      if (category && !list.includes(category)) list.unshift(category);
      document.cookie = `oz_interests=${encodeURIComponent(list.slice(0, 6).join(","))};path=/;max-age=2592000`;
      if (city) document.cookie = `oz_loc=${encodeURIComponent(city)};path=/;max-age=2592000`;
    } catch {}
  }, [category, city]);
  return null;
}