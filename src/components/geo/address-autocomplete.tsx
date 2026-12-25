"use client";

import { useEffect, useRef, useState } from "react";
import { Loader2, MapPin } from "lucide-react";
import { Input } from "@/components/ui";
import type { AddressSuggestion } from "@/lib/geo/types";

export function AddressAutocomplete({ id, value, onChange, onSelect, countryCode, placeholder }: {
  id: string;
  value: string;
  onChange: (v: string) => void;
  onSelect: (s: AddressSuggestion) => void;
  countryCode?: string;
  placeholder?: string;
}) {
  const [items, setItems] = useState<AddressSuggestion[]>([]);
  const [open, setOpen] = useState(false);
  const [loading, setLoading] = useState(false);
  const [active, setActive] = useState(-1);
  const skipNext = useRef(false);
  const boxRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (skipNext.current) { skipNext.current = false; return; }
    const q = value.trim();
    if (q.length < 3) { setItems([]); setOpen(false); return; }
    const ctrl = new AbortController();
    const t = setTimeout(async () => {
      setLoading(true);
      try {
        const res = await fetch(
          `/api/geo/search?q=${encodeURIComponent(q)}${countryCode ? `&country=${countryCode}` : ""}`,
          { signal: ctrl.signal }
        );
        const json = await res.json();
        const results = (json.results ?? []) as AddressSuggestion[];
        setItems(results);
        setOpen(results.length > 0);
        setActive(-1);
      } catch { /* aborted or offline */ } finally { setLoading(false); }
    }, 350);
    return () => { clearTimeout(t); ctrl.abort(); };
  }, [value, countryCode]);

  useEffect(() => {
    function onDoc(e: MouseEvent) {
      if (boxRef.current && !boxRef.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", onDoc);
    return () => document.removeEventListener("mousedown", onDoc);
  }, []);

  function pick(s: AddressSuggestion) {
    skipNext.current = true;
    onChange(s.addressLine1 ?? s.name ?? s.label);
    onSelect(s);
    setOpen(false);
    setItems([]);
  }

  return (
    <div ref={boxRef} className="relative">
      <div className="relative">
        <Input
          id={id} value={value} maxLength={200} autoComplete="off"
          placeholder={placeholder ?? "Start typing your street address..."}
          onChange={(e) => onChange(e.target.value)}
          onKeyDown={(e) => {
            if (!open || !items.length) return;
            if (e.key === "ArrowDown") { e.preventDefault(); setActive((a) => Math.min(a + 1, items.length - 1)); }
            else if (e.key === "ArrowUp") { e.preventDefault(); setActive((a) => Math.max(a - 1, 0)); }
            else if (e.key === "Enter" && active >= 0) { e.preventDefault(); pick(items[active]); }
            else if (e.key === "Escape") setOpen(false);
          }}
        />
        {loading && <Loader2 className="absolute right-3 top-1/2 size-4 -translate-y-1/2 animate-spin text-navy-600" />}
      </div>
      {open && (
        <ul role="listbox" className="absolute z-[1100] mt-1 max-h-64 w-full overflow-y-auto rounded-lg border border-line bg-white py-1 shadow-lg">
          {items.map((s, i) => (
            <li key={s.placeId + i}>
              <button
                type="button" role="option" aria-selected={i === active}
                onMouseEnter={() => setActive(i)}
                onClick={() => pick(s)}
                className={"flex w-full items-start gap-2 px-3 py-2 text-left text-sm " + (i === active ? "bg-soft" : "")}
              >
                <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <span>{s.label}</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}