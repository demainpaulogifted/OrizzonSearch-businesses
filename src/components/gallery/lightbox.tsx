"use client";

import { useEffect } from "react";
import Image from "next/image";
import { X, ChevronLeft, ChevronRight } from "lucide-react";

export type GalleryImage = { src: string; alt: string; caption?: string };

export function Lightbox({ images, index, onClose, onPrev, onNext }: {
  images: GalleryImage[];
  index: number;
  onClose: () => void;
  onPrev: () => void;
  onNext: () => void;
}) {
  useEffect(() => {
    function onKey(e: KeyboardEvent) {
      if (e.key === "Escape") onClose();
      if (e.key === "ArrowLeft") onPrev();
      if (e.key === "ArrowRight") onNext();
    }
    document.addEventListener("keydown", onKey);
    return () => document.removeEventListener("keydown", onKey);
  }, [onClose, onPrev, onNext]);

  const img = images[index];
  if (!img) return null;

  return (
    <div className="fixed inset-0 z-[100] bg-navy-950/90" role="dialog" aria-modal="true">
      <div className="flex h-full flex-col items-center justify-center px-4">
        <div className="relative flex max-h-[80vh] max-w-5xl flex-1 items-center">
          <Image src={img.src} alt={img.alt} width={1200} height={800} className="max-h-[80vh] w-auto rounded-lg object-contain" />
        </div>
        {img.caption && <p className="mt-3 text-sm text-white/80">{img.caption}</p>}
      </div>
      <button onClick={onClose} aria-label="Close" className="absolute right-4 top-4 rounded-full bg-white/10 p-2 text-white hover:bg-white/20">
        <X className="size-5" />
      </button>
      <button onClick={onPrev} aria-label="Previous" className="absolute left-4 top-1/2 -translate-y-1/2 rounded-full bg-white/10 p-3 text-white hover:bg-white/20">
        <ChevronLeft className="size-5" />
      </button>
      <button onClick={onNext} aria-label="Next" className="absolute right-4 top-1/2 -translate-y-1/2 rounded-full bg-white/10 p-3 text-white hover:bg-white/20">
        <ChevronRight className="size-5" />
      </button>
    </div>
  );
}