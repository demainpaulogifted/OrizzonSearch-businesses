"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { Check, ChevronDown, Search } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { cn } from "@/lib/utils";

type CountryOption = { code: string; name: string; listings_enabled: boolean };

export function flagEmoji(code: string) {
  return code.toUpperCase().replace(/./g, (c) => String.fromCodePoint(127397 + c.charCodeAt(0)));
}

export function CountrySelect({ id, value, onChange }: {
  id?: string;
  value: string;
  onChange: (code: string) => void;
}) {
  const [countries, setCountries] = useState<CountryOption[]>([]);
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState("");
  const [loading, setLoading] = useState(true);
  const rootRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const supabase = createClient();
      const { data } = await supabase
        .from("country_listing_status")
        .select("code,name,listings_enabled")
        .order("listings_enabled", { ascending: false })
        .order("name");
      if (!cancelled) {
        setCountries((data ?? []) as CountryOption[]);
        setLoading(false);
      }
    })();
    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    function onDoc(e: MouseEvent) {
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", onDoc);
    return () => document.removeEventListener("mousedown", onDoc);
  }, []);

  const selected = countries.find((c) => c.code === value);
  const filtered = useMemo(() => {
    const t = q.trim().toLowerCase();
    return t ? countries.filter((c) => c.name.toLowerCase().includes(t) || c.code.toLowerCase() === t) : countries;
  }, [countries, q]);

  return (
    <div ref={rootRef} className="relative">
      <button
        id={id} type="button"
        onClick={() => setOpen((o) => !o)}
        aria-haspopup="listbox" aria-expanded={open}
        className="flex h-11 w-full items-center justify-between rounded-lg border border-line bg-white px-3 text-left text-sm"
      >
        <span className="truncate">
          {selected ? `${flagEmoji(selected.code)} ${selected.name}` : loading ? "Loading countries..." : "Select country"}
        </span>
        <ChevronDown className="size-4 shrink-0 text-navy-600" />
      </button>
      {open && (
        <div className="absolute z-[1100] mt-1 w-full overflow-hidden rounded-lg border border-line bg-white shadow-lg">
          <div className="flex items-center gap-2 border-b border-line px-3">
            <Search className="size-4 text-navy-600" />
            <input
              autoFocus value={q}
              onChange={(e) => setQ(e.target.value)}
              onKeyDown={(e) => e.key === "Escape" && setOpen(false)}
              placeholder="Search 200+ countries..."
              className="h-10 w-full text-sm outline-none"
            />
          </div>
          <ul role="listbox" className="max-h-64 overflow-y-auto py-1">
            {filtered.map((c) => (
              <li key={c.code}>
                <button
                  type="button" role="option" aria-selected={c.code === value}
                  disabled={!c.listings_enabled}
                  onClick={() => { onChange(c.code); setOpen(false); setQ(""); }}
                  className={cn(
                    "flex w-full items-center gap-2 px-3 py-2 text-left text-sm",
                    c.listings_enabled ? "hover:bg-soft" : "cursor-not-allowed opacity-50",
                    c.code === value && "bg-soft font-semibold"
                  )}
                >
                  <span>{flagEmoji(c.code)}</span>
                  <span className="flex-1 truncate">{c.name}</span>
                  {!c.listings_enabled && (
                    <span className="text-[10px] font-semibold uppercase text-navy-600">Coming soon</span>
                  )}
                  {c.code === value && <Check className="size-4 text-primary-600" />}
                </button>
              </li>
            ))}
            {!filtered.length && <li className="px-3 py-2 text-sm text-navy-600">No country matches.</li>}
          </ul>
        </div>
      )}
    </div>
  );
}