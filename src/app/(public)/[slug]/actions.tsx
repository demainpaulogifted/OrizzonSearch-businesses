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