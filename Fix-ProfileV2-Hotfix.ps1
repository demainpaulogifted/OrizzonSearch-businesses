# Fix-ProfileV2-Hotfix.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }

function Write-Utf8([string]$Path, [string]$Content) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $Path" -ForegroundColor Green
}

# ---------- 1) Shared server-safe hours helper ----------
$hoursLib = @'
export type HourRow = { weekday: number; opens_at: string | null; closes_at: string | null; is_closed: boolean };

export function hoursAre247(hours: HourRow[]) {
  return hours.length === 7 && hours.every((h) =>
    !h.is_closed && !!h.opens_at && !!h.closes_at &&
    h.opens_at.slice(0, 5) === "00:00" && h.closes_at.slice(0, 5) === "23:59");
}
'@
Write-Utf8 "src/lib/hours.ts" $hoursLib

# ---------- 2) Rewrite profile-maps-shell.tsx (imports helper instead of defining it) ----------
$shell = @'
"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { BadgeCheck, ChevronDown, ChevronUp, Clock, Star } from "lucide-react";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import type { GalleryImage } from "@/components/gallery/lightbox";
import { hoursAre247, type HourRow } from "@/lib/hours";

const DAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
const WD_INDEX: Record<string, number> = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };

function formatTime(t: string | null) {
  if (!t) return "";
  const [h, m] = t.slice(0, 5).split(":").map(Number);
  const ampm = h >= 12 ? "PM" : "AM";
  const hr = h % 12 || 12;
  return hr + ":" + String(m).padStart(2, "0") + " " + ampm;
}

// Evaluate open/closed in the business timezone (Africa/Lagos), on the client only,
// so SSR (UTC on Vercel) can never disagree with hydration.
function openStatus(hours: HourRow[], timeZone = "Africa/Lagos") {
  if (!hours.length) return null;
  if (hoursAre247(hours)) return { label: "Open 24 hours", detail: null as string | null };
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone, weekday: "short", hour: "2-digit", minute: "2-digit", hour12: false,
  }).formatToParts(new Date());
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? "";
  const wd = WD_INDEX[get("weekday")] ?? 0;
  const mins = (Number(get("hour")) % 24) * 60 + Number(get("minute"));
  const h = hours.find((x) => x.weekday === wd);
  if (!h || h.is_closed || !h.opens_at || !h.closes_at) return { label: "Closed", detail: null as string | null };
  const toMin = (t: string) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3, 5));
  const open = toMin(h.opens_at), close = toMin(h.closes_at);
  if (mins < open) return { label: "Closed", detail: "Opens " + formatTime(h.opens_at) };
  if (mins >= close) return { label: "Closed", detail: null as string | null };
  return { label: "Open", detail: "Closes " + formatTime(h.closes_at) };
}

export function MapsStyleHeader({
  name, logoUrl, coverUrl, verified, categoryName, city, stateRegion,
  rating, reviewCount, googleRating, googleReviewCount, is247, claimed,
}: {
  name: string; logoUrl: string | null; coverUrl: string | null; verified: boolean;
  categoryName: string | null; city: string | null; stateRegion: string | null;
  rating: number; reviewCount: number; googleRating: number | null; googleReviewCount: number | null;
  is247?: boolean; claimed?: boolean;
}) {
  const displayRating = rating > 0 ? rating : googleRating;
  const displayCount = reviewCount > 0 ? reviewCount : googleReviewCount;
  const place = [city, stateRegion].filter(Boolean).join(", ");

  return (
    <div>
      <div className="relative h-44 overflow-hidden bg-navy-900 sm:h-56 md:h-64">
        {coverUrl ? (
          <Image src={coverUrl} alt="" fill priority className="object-cover" sizes="100vw" />
        ) : (
          <div className="absolute inset-0 bg-gradient-to-br from-brand-600 via-primary-600 to-navy-900" />
        )}
        {logoUrl && (
          <div className="absolute bottom-3 left-4 size-[72px] overflow-hidden rounded-full border-[3px] border-white bg-white shadow-lg sm:size-20 md:size-24">
            <img src={logoUrl} alt={name + " logo"} className="size-full object-contain p-1" />
          </div>
        )}
      </div>

      <div className="px-4 pt-3">
        <div className="flex items-center gap-1.5">
          <h1 className="text-xl font-bold tracking-tight text-navy-900 sm:text-2xl">{name}</h1>
          {verified && (
            <span className="inline-flex size-5 items-center justify-center rounded-full bg-primary-600 text-white" title="Verified">
              <BadgeCheck className="size-3.5" strokeWidth={2.5} />
            </span>
          )}
        </div>

        {displayRating != null && Number(displayRating) > 0 && (
          <div className="mt-1 flex flex-wrap items-center gap-1 text-sm text-navy-700">
            <span className="font-semibold tabular-nums">{Number(displayRating).toFixed(1)}</span>
            <span className="inline-flex text-accent-400">
              {Array.from({ length: 5 }).map((_, i) => (
                <Star key={i} className={"size-3.5 " + (i < Math.round(Number(displayRating)) ? "fill-accent-400 text-accent-400" : "text-navy-100")} />
              ))}
            </span>
            {displayCount != null && displayCount > 0 && (
              <span className="text-navy-500">({displayCount} {displayCount === 1 ? "review" : "reviews"})</span>
            )}
          </div>
        )}

        <p className="mt-0.5 text-sm text-navy-600">
          {[categoryName, place].filter(Boolean).join(" \u00B7 ")}
        </p>

        {(is247 || claimed) && (
          <div className="mt-2 flex flex-wrap items-center gap-2">
            {is247 && (
              <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2.5 py-1 text-xs font-semibold text-emerald-700">
                <Clock className="size-3" /> Open 24 hours
              </span>
            )}
            {claimed && (
              <span className="inline-flex items-center gap-1 rounded-full bg-soft px-2.5 py-1 text-xs font-semibold text-navy-600">
                <BadgeCheck className="size-3 text-primary-600" /> Claimed by owner
              </span>
            )}
          </div>
        )}
      </div>
    </div>
  );
}

export function MapsStylePhotos({ images }: { images: GalleryImage[] }) {
  if (!images.length) return null;
  return (
    <section className="px-4 pt-5">
      <BusinessGallery images={images} maxStrip={4} />
    </section>
  );
}

export function MapsStyleInfoHours({
  verified, claimStatus, hours,
}: { verified: boolean; claimStatus: string | null; hours: HourRow[] }) {
  const [open, setOpen] = useState(true);
  const [status, setStatus] = useState<{ label: string; detail: string | null } | null>(null);
  const claimed = claimStatus === "claimed" || claimStatus === "verified" || verified;

  useEffect(() => {
    const tick = () => setStatus(openStatus(hours));
    tick();
    const t = setInterval(tick, 60000);
    return () => clearInterval(t);
  }, [hours]);

  return (
    <section className="px-4 pt-5">
      <div className="flex items-center justify-between">
        <h2 className="text-base font-bold text-navy-900">Hours</h2>
        {verified && (
          <span className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-700">
            <span className="inline-flex size-4 items-center justify-center rounded-full bg-emerald-100">
              <BadgeCheck className="size-3 text-emerald-600" />
            </span>
            Verified
          </span>
        )}
      </div>
      {claimed && <p className="mt-1 text-sm text-navy-600">Claimed and verified by the business</p>}

      {status && (
        <button type="button" onClick={() => setOpen((v) => !v)} className="mt-3 flex w-full items-center justify-between text-left">
          <span className="text-sm">
            <span className={status.label.startsWith("Open") ? "font-semibold text-emerald-700" : "font-semibold text-red-600"}>
              {status.label}
            </span>
            {status.detail && <span className="text-navy-600"> {"\u00B7"} {status.detail}</span>}
          </span>
          {open ? <ChevronUp className="size-4 text-navy-500" /> : <ChevronDown className="size-4 text-navy-500" />}
        </button>
      )}

      {open && hours.length > 0 && !hoursAre247(hours) && (
        <div className="mt-2 space-y-1.5">
          {DAY_NAMES.map((day, i) => {
            const h = hours.find((x) => x.weekday === i);
            const closed = !h || h.is_closed || !h.opens_at;
            return (
              <div key={day} className="flex justify-between text-sm">
                <span className="text-navy-700">{day}</span>
                <span className="tabular-nums text-navy-600">
                  {closed ? "Closed" : formatTime(h!.opens_at) + " - " + formatTime(h!.closes_at)}
                </span>
              </div>
            );
          })}
        </div>
      )}

      {!hours.length && (
        <p className="mt-2 flex items-center gap-1.5 text-sm text-navy-500">
          <Clock className="size-4" /> Hours not listed
        </p>
      )}
    </section>
  );
}
'@
Write-Utf8 "src/app/(public)/[slug]/profile-maps-shell.tsx" $shell

# ---------- 3) page.tsx: import hoursAre247 from the server-safe lib ----------
$pagePath = "src/app/(public)/[slug]/page.tsx"
$page = [System.IO.File]::ReadAllText($pagePath)
$oldImport = 'import { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours, hoursAre247 } from "./profile-maps-shell";'
$newImport = 'import { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours } from "./profile-maps-shell";' + [Environment]::NewLine + 'import { hoursAre247 } from "@/lib/hours";'
if ($page.Contains($oldImport)) {
  Write-Utf8 $pagePath $page.Replace($oldImport, $newImport)
} elseif ($page.Contains('from "@/lib/hours"')) {
  Write-Host "  page.tsx already patched" -ForegroundColor Yellow
} else {
  throw "Could not find the profile-maps-shell import line in page.tsx - paste the error here."
}

# ---------- 4) next.config.ts: allow phone preview over LAN ----------
$cfgPath = "next.config.ts"
$cfg = [System.IO.File]::ReadAllText($cfgPath)
if ($cfg -notmatch "allowedDevOrigins") {
  $anchor = 'const nextConfig: NextConfig = {'
  if (-not $cfg.Contains($anchor)) { throw "next.config.ts shape changed - add allowedDevOrigins manually." }
  $cfg = $cfg.Replace($anchor, $anchor + [Environment]::NewLine + '  allowedDevOrigins: ["192.168.0.153"],')
  Write-Utf8 $cfgPath $cfg
} else { Write-Host "  next.config.ts already has allowedDevOrigins" -ForegroundColor Yellow }

# ---------- 5) Favicon (fixes /favicon.ico 404) ----------
$icon = @'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#7C3AED"/><circle cx="28" cy="28" r="12" fill="none" stroke="#ffffff" stroke-width="5"/><line x1="37" y1="37" x2="48" y2="48" stroke="#ffffff" stroke-width="6" stroke-linecap="round"/></svg>
'@
Write-Utf8 "src/app/icon.svg" $icon

Write-Host "`nHOTFIX DONE. Restart dev: npm run dev" -ForegroundColor Cyan