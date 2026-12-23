"use client";
import { useState } from "react";
import Image from "next/image";
import { X, MessageCircle, ExternalLink } from "lucide-react";
import { Card, buttonClasses } from "@/components/ui";

export function ProductCard({ p, whatsapp }: { p: any; whatsapp: string | null }) {
  const [open, setOpen] = useState(false);
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  const waHref = wa ? `https://wa.me/${wa}?text=${encodeURIComponent("Hello, I am interested in: " + (p.title ?? ""))}` : null;
  return (
    <>
      <Card className="overflow-hidden">
        <button type="button" onClick={() => setOpen(true)} className="block w-full text-left">
          {p.image_url && (
            <div className="relative h-24">
              <Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
            </div>
          )}
          <div className="p-3">
            <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
            {typeof p.price === "number" && p.price > 0 && (
              <p className="mt-0.5 text-xs font-semibold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>
            )}
            {p.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{p.description}</p>}
          </div>
        </button>
        <div className="px-3 pb-3">
          <button type="button" onClick={() => setOpen(true)} className={buttonClasses("primary", "sm", "w-full")}>View details</button>
        </div>
      </Card>

      {open && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-navy-950/60 p-0 sm:items-center sm:p-4" onClick={() => setOpen(false)}>
          <div className="max-h-[90vh] w-full max-w-lg overflow-y-auto rounded-t-2xl bg-white sm:rounded-2xl" onClick={(e) => e.stopPropagation()}>
            <div className="relative h-56 bg-navy-900">
              {p.image_url && <Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="100vw" />}
              <button type="button" onClick={() => setOpen(false)} aria-label="Close" className="absolute right-3 top-3 flex size-9 items-center justify-center rounded-full bg-white/90 text-navy-900"><X className="size-4" /></button>
            </div>
            <div className="p-5">
              <h3 className="text-lg font-extrabold text-navy-900">{p.title}</h3>
              {typeof p.price === "number" && p.price > 0 && (
                <p className="mt-1 text-base font-bold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>
              )}
              {p.description && <p className="mt-3 whitespace-pre-line text-sm leading-6 text-navy-700">{p.description}</p>}
              <div className="mt-5 flex flex-wrap gap-2">
                {waHref && <a href={waHref} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "md", "flex-1")}><MessageCircle className="size-4" /> Order on WhatsApp</a>}
                {p.external_link && <a href={p.external_link} target="_blank" rel="noopener noreferrer" className={buttonClasses("outline", "md", "flex-1")}><ExternalLink className="size-4" /> Inquire</a>}
              </div>
            </div>
          </div>
        </div>
      )}
    </>
  );
}