$ErrorActionPreference = "Stop"
if (-not (Test-Path ".git")) { throw "cd into the OrizzonSearch-businesses repo root first." }

$utf8 = New-Object System.Text.UTF8Encoding($false)
function Put($path, $text) {
  $p = Join-Path (Get-Location) $path
  $d = Split-Path $p -Parent
  if ($d) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [IO.File]::WriteAllText($p, $text, $utf8)
  Write-Host "wrote $path"
}

# --- 1) Gallery: horizontal strip + vertical View all ---
Put "src/components/gallery/business-gallery.tsx" @'
"use client";

import { useState } from "react";
import Image from "next/image";
import { GalleryImage, Lightbox } from "./lightbox";

export function BusinessGallery({
  images,
  maxStrip = 4,
}: {
  images: GalleryImage[];
  maxStrip?: number;
}) {
  const [index, setIndex] = useState<number | null>(null);
  const [showAll, setShowAll] = useState(false);

  if (images.length === 0) return null;

  const open = (i: number) => setIndex(i);
  const close = () => setIndex(null);
  const next = () => setIndex((i) => (i === null ? null : (i + 1) % images.length));
  const prev = () => setIndex((i) => (i === null ? null : (i - 1 + images.length) % images.length));

  const strip = images.slice(0, maxStrip);

  return (
    <>
      <div className="mb-2 flex items-center justify-between">
        <h2 className="text-base font-bold text-navy-900">Photos</h2>
        {images.length > maxStrip && (
          <button
            type="button"
            onClick={() => setShowAll((v) => !v)}
            className="text-sm font-semibold text-primary-600 hover:text-primary-700"
          >
            {showAll ? "Show less" : "View all"}
          </button>
        )}
      </div>

      {!showAll ? (
        <div className="flex gap-2 overflow-x-auto pb-1">
          {strip.map((img, i) => (
            <button
              key={i}
              type="button"
              onClick={() => open(i)}
              className="relative h-20 w-20 shrink-0 overflow-hidden rounded-lg border border-line bg-soft sm:h-24 sm:w-24"
            >
              <Image src={img.src} alt={img.alt} fill sizes="96px" className="object-cover" />
            </button>
          ))}
        </div>
      ) : (
        <div className="flex flex-col gap-3">
          {images.map((img, i) => (
            <button
              key={i}
              type="button"
              onClick={() => open(i)}
              className="relative w-full overflow-hidden rounded-xl border border-line bg-soft"
              style={{ aspectRatio: "16/10" }}
            >
              <Image src={img.src} alt={img.alt} fill sizes="(max-width:768px) 100vw, 70vw" className="object-cover" />
            </button>
          ))}
        </div>
      )}

      {index !== null && (
        <Lightbox images={images} index={index} onClose={close} onPrev={prev} onNext={next} />
      )}
    </>
  );
}
'@

# --- 2) Actions: Call | Directions | Website pills ---
Put "src/app/(public)/[slug]/actions.tsx" @'
"use client";

import { useState, useTransition } from "react";
import { Globe, Heart, MapPin, Phone, Share2, UserPlus } from "lucide-react";
import { toggleFollowBusiness, toggleSaveBusiness } from "@/lib/customer/actions";
import { recordEventClient } from "@/lib/analytics-client";
import { Button } from "@/components/ui";
import { useToast } from "@/components/toast";
import { cn } from "@/lib/utils";

export function ProfileActions({
  businessId, slug, phone, website, saved, following, lat, lng,
}: {
  businessId: string; slug: string; phone: string | null; website: string | null;
  saved: boolean; following: boolean; lat: number | null; lng: number | null;
}) {
  const [isSaved, setIsSaved] = useState(saved);
  const [isFollowing, setIsFollowing] = useState(following);
  const [pending, start] = useTransition();
  const { push } = useToast();

  function toggleSave() {
    start(async () => {
      const fd = new FormData();
      fd.set("businessId", businessId);
      const r = await toggleSaveBusiness({ ok: false, message: null, error: null }, fd);
      if (r.ok) {
        setIsSaved(r.saved ?? !isSaved);
        push(r.message ?? (r.saved ? "Saved" : "Removed"), "success");
      } else push(r.error ?? "Failed", "error");
    });
  }

  function toggleFollow() {
    start(async () => {
      const fd = new FormData();
      fd.set("businessId", businessId);
      const r = await toggleFollowBusiness({ ok: false, message: null, error: null }, fd);
      if (r.ok) {
        setIsFollowing(r.following ?? !isFollowing);
        push(r.message ?? "Updated", "success");
      } else push(r.error ?? "Failed", "error");
    });
  }

  function share() {
    const url = `${location.origin}/${slug}`;
    navigator.clipboard?.writeText(url);
    push("Link copied", "success");
  }

  function directions() {
    if (lat != null && lng != null) {
      recordEventClient(businessId, "direction_click");
      window.open(`https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`, "_blank");
    } else push("No coordinates on file", "info");
  }

  const pill =
    "inline-flex flex-1 items-center justify-center gap-1.5 rounded-full border border-line bg-white px-3 py-2.5 text-sm font-semibold text-navy-800 shadow-sm transition hover:bg-soft active:scale-[0.98]";

  return (
    <div className="space-y-3">
      <div className="flex gap-2">
        {phone && (
          <a href={`tel:${phone}`} onClick={() => recordEventClient(businessId, "call_click")} className={pill}>
            <Phone className="size-4 text-primary-600" /> Call
          </a>
        )}
        <button type="button" onClick={directions} className={pill}>
          <MapPin className="size-4 text-primary-600" /> Directions
        </button>
        {website && (
          <a href={website} target="_blank" rel="noopener noreferrer" onClick={() => recordEventClient(businessId, "website_click")} className={pill}>
            <Globe className="size-4 text-primary-600" /> Website
          </a>
        )}
      </div>
      <div className="flex gap-2">
        <Button variant={isSaved ? "primary" : "outline"} size="sm" onClick={toggleSave} disabled={pending} className="flex-1 rounded-full">
          <Heart className={cn("size-4", isSaved && "fill-white")} />
          {isSaved ? "Saved" : "Save"}
        </Button>
        <Button variant={isFollowing ? "primary" : "outline"} size="sm" onClick={toggleFollow} disabled={pending} className="flex-1 rounded-full">
          <UserPlus className="size-4" /> {isFollowing ? "Following" : "Follow"}
        </Button>
        <Button variant="ghost" size="sm" onClick={share} className="rounded-full px-3">
          <Share2 className="size-4" />
        </Button>
      </div>
    </div>
  );
}
'@

# --- 3) Maps-style shell ---
Put "src/app/(public)/[slug]/profile-maps-shell.tsx" @'
"use client";

import { useState } from "react";
import Image from "next/image";
import { BadgeCheck, ChevronDown, ChevronUp, Clock, Star } from "lucide-react";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import type { GalleryImage } from "@/components/gallery/lightbox";

const DAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

type HourRow = { weekday: number; opens_at: string | null; closes_at: string | null; is_closed: boolean };

function formatTime(t: string | null) {
  if (!t) return "";
  const [h, m] = t.slice(0, 5).split(":").map(Number);
  const ampm = h >= 12 ? "PM" : "AM";
  const hr = h % 12 || 12;
  return hr + ":" + String(m).padStart(2, "0") + " " + ampm;
}

function openStatus(hours: HourRow[]) {
  if (!hours.length) return null;
  const now = new Date();
  const wd = now.getDay();
  const h = hours.find((x) => x.weekday === wd);
  if (!h || h.is_closed || !h.opens_at || !h.closes_at) {
    return { label: "Closed", detail: null as string | null };
  }
  return { label: "Open", detail: "Closes " + formatTime(h.closes_at) };
}

export function MapsStyleHeader({
  name, logoUrl, coverUrl, verified, categoryName, city, stateRegion,
  rating, reviewCount, googleRating, googleReviewCount,
}: {
  name: string;
  logoUrl: string | null;
  coverUrl: string | null;
  verified: boolean;
  categoryName: string | null;
  city: string | null;
  stateRegion: string | null;
  rating: number;
  reviewCount: number;
  googleRating: number | null;
  googleReviewCount: number | null;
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
            <span className="inline-flex text-amber-500">
              {Array.from({ length: 5 }).map((_, i) => (
                <Star
                  key={i}
                  className={"size-3.5 " + (i < Math.round(Number(displayRating)) ? "fill-amber-400 text-amber-400" : "text-navy-300")}
                />
              ))}
            </span>
            {displayCount != null && displayCount > 0 && (
              <span className="text-navy-500">({displayCount})</span>
            )}
          </div>
        )}

        <p className="mt-0.5 text-sm text-navy-600">
          {[categoryName, place].filter(Boolean).join(" · ")}
        </p>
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
}: {
  verified: boolean;
  claimStatus: string | null;
  hours: HourRow[];
}) {
  const [open, setOpen] = useState(true);
  const status = openStatus(hours);
  const claimed = claimStatus === "claimed" || claimStatus === "verified" || verified;

  return (
    <section className="px-4 pt-5">
      <div className="flex items-center justify-between">
        <h2 className="text-base font-bold text-navy-900">Info</h2>
        {verified && (
          <span className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-700">
            <span className="inline-flex size-4 items-center justify-center rounded-full bg-emerald-100">
              <BadgeCheck className="size-3 text-emerald-600" />
            </span>
            Verified
          </span>
        )}
      </div>
      {claimed && (
        <p className="mt-1 text-sm text-navy-600">Claimed and verified by the business</p>
      )}

      {status && (
        <button type="button" onClick={() => setOpen((v) => !v)} className="mt-3 flex w-full items-center justify-between text-left">
          <span className="text-sm">
            <span className={status.label === "Open" ? "font-semibold text-emerald-700" : "font-semibold text-red-600"}>
              {status.label}
            </span>
            {status.detail && <span className="text-navy-600"> · {status.detail}</span>}
          </span>
          {open ? <ChevronUp className="size-4 text-navy-500" /> : <ChevronDown className="size-4 text-navy-500" />}
        </button>
      )}

      {open && hours.length > 0 && (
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

Write-Host ""
Write-Host "Component files written."
Write-Host "Now patching page.tsx with simple text replaces..."

$pagePath = "src/app/(public)/[slug]/page.tsx"
$page = [IO.File]::ReadAllText((Join-Path (Get-Location) $pagePath))

# Add import if missing
if ($page -notmatch "profile-maps-shell") {
  $needle = 'import { ReviewForm } from "./review-form";'
  $insert = "import { ReviewForm } from `"./review-form`";`r`nimport { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours } from `"./profile-maps-shell`";"
  if ($page.Contains($needle)) {
    $page = $page.Replace($needle, $insert)
    Write-Host "  import added"
  } else {
    Write-Host "  WARN: could not find ReviewForm import line"
  }
}

# Replace photos block (exact text from current repo)
$oldPhotos = @'
          {galleryImages.length > 0 && (
            <section>
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Photos</h2>
              <BusinessGallery images={galleryImages} />
            </section>
          )}
'@
$newPhotos = @'
          {galleryImages.length > 0 && (
            <MapsStylePhotos images={galleryImages} />
          )}
'@
if ($page.Contains($oldPhotos)) {
  $page = $page.Replace($oldPhotos, $newPhotos)
  Write-Host "  photos section updated"
} else {
  Write-Host "  WARN: photos block not found (may already be updated)"
}

[IO.File]::WriteAllText((Join-Path (Get-Location) $pagePath), $page, $utf8)
Write-Host "wrote $pagePath"

Write-Host ""
Write-Host "Staging and committing..."
git add "src/components/gallery/business-gallery.tsx"
git add "src/app/(public)/[slug]/actions.tsx"
git add "src/app/(public)/[slug]/profile-maps-shell.tsx"
git add "src/app/(public)/[slug]/page.tsx"
git status --short
git commit -m "feat(profile): Maps-style gallery and action pills"
if ($LASTEXITCODE -eq 0) {
  git push
  Write-Host ""
  Write-Host "DONE. Pushed. No business data was removed."
} else {
  Write-Host "Commit skipped or failed. Check git status."
}