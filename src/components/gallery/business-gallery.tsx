"use client";

import { useState } from "react";
import Image from "next/image";
import { GalleryImage, Lightbox } from "./lightbox";

export function BusinessGallery({ images }: { images: GalleryImage[] }) {
  const [index, setIndex] = useState<number | null>(null);
  if (images.length === 0) return null;
  const open = (i: number) => setIndex(i);
  const close = () => setIndex(null);
  const next = () => setIndex((i) => (i === null ? null : (i + 1) % images.length));
  const prev = () => setIndex((i) => (i === null ? null : (i - 1 + images.length) % images.length));

  return (
    <>
      <div className="grid grid-cols-2 gap-2 md:grid-cols-3 lg:grid-cols-4">
        {images.map((img, i) => (
          <button
            key={i}
            onClick={() => open(i)}
            className="group relative overflow-hidden rounded-lg border border-line bg-soft"
          >
            <div className="aspect-square">
              <Image src={img.src} alt={img.alt} fill sizes="(max-width:768px) 50vw, 25vw" className="object-cover transition-transform group-hover:scale-105" />
            </div>
          </button>
        ))}
      </div>
      {index !== null && (
        <Lightbox images={images} index={index} onClose={close} onPrev={prev} onNext={next} />
      )}
    </>
  );
}