"use client";

import { useState, useTransition } from "react";
import { Heart, MapPin, Phone, Share2, UserPlus } from "lucide-react";
import { toggleFollowBusiness, toggleSaveBusiness } from "@/lib/customer/actions";
import { recordEventClient } from "@/lib/analytics-client";
import { Button, buttonClasses } from "@/components/ui";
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
    const url = `${location.origin}/biz/${slug}`;
    navigator.clipboard?.writeText(url);
    push("Link copied", "success");
  }

  function directions() {
    if (lat != null && lng != null) {
      recordEventClient(businessId, "direction_click");
      window.open(`https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`, "_blank");
    } else push("No coordinates on file", "info");
  }

  return (
    <div className="grid grid-cols-2 gap-2 md:grid-cols-4">
      {phone && (
        <a
          href={`tel:${phone}`} onClick={() => recordEventClient(businessId, "call_click")}
          className={buttonClasses("primary", "md")}
        >
          <Phone className="size-4" /> Call
        </a>
      )}
      {website && (
        <a
          href={website} target="_blank" rel="noopener"
          onClick={() => recordEventClient(businessId, "website_click")}
          className={buttonClasses("brand", "md")}
        >
          Visit website
        </a>
      )}
      <Button variant="outline" onClick={directions}>
        <MapPin className="size-4" /> Directions
      </Button>
      <Button
        variant={isSaved ? "primary" : "outline"}
        onClick={toggleSave}
        disabled={pending}
      >
        <Heart className={cn("size-4", isSaved && "fill-white")} />
        {isSaved ? "Saved" : "Save"}
      </Button>
      <Button
        variant={isFollowing ? "primary" : "outline"}
        onClick={toggleFollow}
        disabled={pending}
        className="col-span-2 md:col-span-1"
      >
        <UserPlus className="size-4" /> {isFollowing ? "Following" : "Follow"}
      </Button>
      <Button variant="ghost" onClick={share} className="col-span-2 md:col-span-1">
        <Share2 className="size-4" /> Share
      </Button>
    </div>
  );
}