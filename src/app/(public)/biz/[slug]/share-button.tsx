"use client";
import { Share2 } from "lucide-react";
import { buttonClasses } from "@/components/ui";
export function ShareButton({ slug }: { slug: string }) {
  return (
    <button type="button" className={buttonClasses("outline", "sm")}
      onClick={() => {
        const url = `${window.location.origin}/biz/${slug}`;
        if (navigator.share) { navigator.share({ url }).catch(() => navigator.clipboard?.writeText(url)); }
        else { navigator.clipboard?.writeText(url); }
      }}>
      <Share2 className="size-4" /> Share
    </button>
  );
}