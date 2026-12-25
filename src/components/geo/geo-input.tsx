"use client";

import { Input } from "@/components/ui";

export function GeoInput({ id, value, onChange, options, placeholder, maxLength = 80, required, loading }: {
  id: string;
  value: string;
  onChange: (v: string) => void;
  options: string[];
  placeholder?: string;
  maxLength?: number;
  required?: boolean;
  loading?: boolean;
}) {
  return (
    <>
      <Input
        id={id}
        list={`${id}-options`}
        value={value}
        required={required}
        maxLength={maxLength}
        placeholder={loading ? "Loading..." : placeholder}
        onChange={(e) => onChange(e.target.value)}
        autoComplete="off"
      />
      <datalist id={`${id}-options`}>
        {options.map((o) => <option key={o} value={o} />)}
      </datalist>
    </>
  );
}