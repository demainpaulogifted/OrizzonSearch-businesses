"use client";

import { useEffect, useState } from "react";

export type ProfileTab = { id: string; label: string };

export function ProfileTabs({ tabs }: { tabs: ProfileTab[] }) {
  const [active, setActive] = useState(tabs[0]?.id ?? "");
  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => { for (const e of entries) if (e.isIntersecting) setActive(e.target.id); },
      { rootMargin: "-40% 0px -55% 0px" }
    );
    tabs.forEach((t) => { const el = document.getElementById(t.id); if (el) observer.observe(el); });
    return () => observer.disconnect();
  }, [tabs]);
  if (tabs.length < 2) return null;
  return (
    <nav aria-label="Profile sections" className="no-scrollbar sticky top-16 z-30 -mx-4 overflow-x-auto border-b border-line bg-white/95 backdrop-blur sm:mx-0">
      <div className="flex gap-1 px-4 sm:px-0">
        {tabs.map((t) => (
          <a key={t.id} href={`#${t.id}`} onClick={() => setActive(t.id)}
            className={"whitespace-nowrap border-b-2 px-3 py-3 text-sm font-semibold transition-colors " +
              (active === t.id ? "border-primary-600 text-primary-700" : "border-transparent text-navy-600 hover:text-navy-900")}>
            {t.label}
          </a>
        ))}
      </div>
    </nav>
  );
}