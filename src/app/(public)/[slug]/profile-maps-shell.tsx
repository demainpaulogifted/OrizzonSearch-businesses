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
          {[categoryName, place].filter(Boolean).join(" Â· ")}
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
            {status.detail && <span className="text-navy-600"> Â· {status.detail}</span>}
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