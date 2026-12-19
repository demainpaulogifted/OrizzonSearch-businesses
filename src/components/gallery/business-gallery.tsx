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