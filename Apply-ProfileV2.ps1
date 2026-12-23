# Apply-ProfileV2.ps1 - OrizzonSearch Profile V2 (approved design)
# Run: powershell -NoProfile -ExecutionPolicy Bypass -File .\Apply-ProfileV2.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json") -or -not (Test-Path "src")) { throw "Run from repo root (OrizzonSearch-businesses)." }

function Write-Utf8([string]$Path, [string]$Content) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $Path" -ForegroundColor Green
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backup = ".backups/profile-v2-$stamp"
New-Item -ItemType Directory -Force -Path $backup | Out-Null
$shellPath = "src/app/(public)/[slug]/profile-maps-shell.tsx"
$pagePath  = "src/app/(public)/[slug]/page.tsx"
$seoPath   = "src/lib/seo-rich.ts"
foreach ($p in @($shellPath, $pagePath, $seoPath)) {
  if (Test-Path $p) { Copy-Item $p (Join-Path $backup (Split-Path -Leaf $p)) -Force }
}
Write-Host "Backups in $backup" -ForegroundColor Cyan

# ---------- 1) profile-maps-shell.tsx (mojibake fix, 24/7, Lagos timezone, claimed chip) ----------
$shell = @'
"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { BadgeCheck, ChevronDown, ChevronUp, Clock, Star } from "lucide-react";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import type { GalleryImage } from "@/components/gallery/lightbox";

const DAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
const WD_INDEX: Record<string, number> = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };

type HourRow = { weekday: number; opens_at: string | null; closes_at: string | null; is_closed: boolean };

function formatTime(t: string | null) {
  if (!t) return "";
  const [h, m] = t.slice(0, 5).split(":").map(Number);
  const ampm = h >= 12 ? "PM" : "AM";
  const hr = h % 12 || 12;
  return hr + ":" + String(m).padStart(2, "0") + " " + ampm;
}

export function hoursAre247(hours: HourRow[]) {
  return hours.length === 7 && hours.every((h) =>
    !h.is_closed && !!h.opens_at && !!h.closes_at &&
    h.opens_at.slice(0, 5) === "00:00" && h.closes_at.slice(0, 5) === "23:59");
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
Write-Utf8 $shellPath $shell

# ---------- 2) New components ----------
$tabs = @'
"use client";

import { useEffect, useState } from "react";

export type ProfileTab = { id: string; label: string };

export function ProfileTabs({ tabs }: { tabs: ProfileTab[] }) {
  const [active, setActive] = useState(tabs[0]?.id ?? "");
  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => { for (const e of entries) if (e.isIntersecting) setActive(e.target.id); },
      { rootMargin: "-40% 0px -55% 0px" }
    );
    tabs.forEach((t) => { const el = document.getElementById(t.id); if (el) observer.observe(el); });
    return () => observer.disconnect();
  }, [tabs]);
  if (tabs.length < 2) return null;
  return (
    <nav aria-label="Profile sections" className="no-scrollbar sticky top-0 z-30 -mx-4 overflow-x-auto border-b border-line bg-white/95 backdrop-blur sm:mx-0">
      <div className="flex gap-1 px-4 sm:px-0">
        {tabs.map((t) => (
          <a key={t.id} href={`#${t.id}`} onClick={() => setActive(t.id)}
            className={"whitespace-nowrap border-b-2 px-3 py-3 text-sm font-semibold transition-colors " +
              (active === t.id ? "border-primary-600 text-primary-700" : "border-transparent text-navy-600 hover:text-navy-900")}>
            {t.label}
          </a>
        ))}
      </div>
    </nav>
  );
}
'@
Write-Utf8 "src/components/profile/profile-tabs.tsx" $tabs

$glance = @'
import { CalendarCheck, Sparkles } from "lucide-react";

export function AtAGlance({ foundedYear, highlights }: { foundedYear: number | null; highlights: string[] }) {
  const items = [...(foundedYear ? [`Founded ${foundedYear}`] : []), ...highlights];
  if (!items.length) return null;
  return (
    <section aria-label="At a glance">
      <h2 className="mb-2 text-sm font-extrabold text-navy-900">At a glance</h2>
      <div className="flex flex-wrap gap-2">
        {items.map((h, i) => (
          <span key={i} className="inline-flex items-center gap-1.5 rounded-full bg-soft px-3 py-1.5 text-xs font-semibold text-navy-700">
            {i === 0 && foundedYear ? <CalendarCheck className="size-3.5 text-primary-600" /> : <Sparkles className="size-3.5 text-primary-600" />}
            {h}
          </span>
        ))}
      </div>
    </section>
  );
}
'@
Write-Utf8 "src/components/profile/at-a-glance.tsx" $glance

$rating = @'
import { Star } from "lucide-react";

export function RatingSummary({ average, total, counts }: { average: number; total: number; counts: Record<number, number> }) {
  if (!total) return null;
  return (
    <div className="mb-4 grid grid-cols-[auto_1fr] items-center gap-4 rounded-xl border border-line bg-white p-4">
      <div className="text-center">
        <p className="text-4xl font-extrabold tabular-nums text-navy-900">{average.toFixed(1)}</p>
        <div className="mt-1 flex justify-center">
          {Array.from({ length: 5 }).map((_, i) => (
            <Star key={i} className={"size-4 " + (i < Math.round(average) ? "fill-accent-400 text-accent-400" : "text-navy-100")} />
          ))}
        </div>
        <p className="mt-1 text-xs text-navy-500">{total} {total === 1 ? "review" : "reviews"}</p>
      </div>
      <div className="space-y-1">
        {[5, 4, 3, 2, 1].map((s) => {
          const n = counts[s] ?? 0;
          const pct = total ? Math.round((n / total) * 100) : 0;
          return (
            <div key={s} className="flex items-center gap-2 text-xs text-navy-600">
              <span className="w-3 tabular-nums">{s}</span>
              <Star className="size-3 fill-accent-400 text-accent-400" />
              <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-soft">
                <div className="h-full rounded-full bg-primary-600" style={{ width: pct + "%" }} />
              </div>
              <span className="w-6 text-right tabular-nums">{n}</span>
            </div>
          );
        })}
      </div>
    </div>
  );
}
'@
Write-Utf8 "src/components/profile/rating-summary.tsx" $rating

$claim = @'
import Link from "next/link";
import { BadgeCheck } from "lucide-react";
import { buttonClasses } from "@/components/ui";

export function ClaimCta({ slug, claimStatus }: { slug: string; claimStatus: string | null }) {
  if (claimStatus === "claimed" || claimStatus === "verified") return null;
  return (
    <section className="flex flex-col gap-3 rounded-xl border border-primary-600/20 bg-primary-50 p-4 sm:flex-row sm:items-center sm:justify-between">
      <div>
        <p className="text-sm font-extrabold text-navy-900">Own this business?</p>
        <p className="mt-0.5 text-xs text-navy-600">Claim this listing free to update details, reply to reviews and get the verified badge.</p>
      </div>
      <Link href={`/dashboard?claim=${slug}`} className={buttonClasses("primary", "sm", "shrink-0")}>
        <BadgeCheck className="size-4" /> Claim this listing
      </Link>
    </section>
  );
}
'@
Write-Utf8 "src/components/profile/claim-cta.tsx" $claim

$contact = @'
import { Globe, Mail, MapPin, MessageCircle, Phone } from "lucide-react";

type Social = { platform: string; url: string };

export function ContactCard({
  phone, publicPhones, publicEmails, website, whatsapp, address, socials, directorySource, directorySourceUrl,
}: {
  phone: string | null; publicPhones: string[]; publicEmails: string[]; website: string | null;
  whatsapp: string | null; address: string | null; socials: Social[];
  directorySource: string | null; directorySourceUrl: string | null;
}) {
  const phones = [phone, ...publicPhones].filter((p): p is string => !!p).filter((p, i, a) => a.indexOf(p) === i);
  let host: string | null = null;
  if (website) { try { host = new URL(website).host; } catch { host = website.replace(/^https?:\/\//, "").split("/")[0]; } }
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  return (
    <div className="space-y-2 text-sm">
      {phones.map((p) => (
        <a key={p} href={`tel:${p.replace(/[^\d+]/g, "")}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <Phone className="size-4 shrink-0 text-primary-600" /> {p}
        </a>
      ))}
      {wa && (
        <a href={`https://wa.me/${wa}`} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <MessageCircle className="size-4 shrink-0 text-emerald-600" /> WhatsApp
        </a>
      )}
      {publicEmails.map((e) => (
        <a key={e} href={`mailto:${e}`} className="flex items-center gap-2 break-all text-navy-700 hover:text-brand-700">
          <Mail className="size-4 shrink-0 text-primary-600" /> {e}
        </a>
      ))}
      {website && host && (
        <a href={website} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <Globe className="size-4 shrink-0 text-primary-600" /> {host}
        </a>
      )}
      {address && (
        <p className="flex items-start gap-2 text-navy-700">
          <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}
        </p>
      )}
      {socials.length > 0 && (
        <div className="flex flex-wrap gap-2 border-t border-line pt-3">
          {socials.map((s, i) => (
            <a key={i} href={s.url} target="_blank" rel="noopener noreferrer"
              className="rounded-lg bg-soft px-2 py-1 text-xs font-semibold capitalize text-navy-700 hover:bg-primary-50 hover:text-primary-700">
              {s.platform}
            </a>
          ))}
        </div>
      )}
      {directorySource && (
        <p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">
          Directory source: {directorySource}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation.
          {directorySourceUrl && <> <a href={directorySourceUrl} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>.</>}
        </p>
      )}
    </div>
  );
}
'@
Write-Utf8 "src/components/profile/contact-card.tsx" $contact

$bar = @'
"use client";

import { useState } from "react";
import { Globe, MessageCircle, Navigation, Phone, Share2 } from "lucide-react";

export function MobileActionBar({
  name, phone, website, whatsapp, lat, lng,
}: { name: string; phone: string | null; website: string | null; whatsapp: string | null; lat: number | null; lng: number | null }) {
  const [copied, setCopied] = useState(false);
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  const directions = lat != null && lng != null
    ? `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`
    : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(name)}`;
  const share = async () => {
    const url = window.location.href;
    if (navigator.share) { try { await navigator.share({ title: name, url }); } catch {} }
    else { try { await navigator.clipboard.writeText(url); setCopied(true); setTimeout(() => setCopied(false), 2000); } catch {} }
  };
  const iconBtn = "flex size-11 shrink-0 items-center justify-center rounded-xl border border-line bg-white text-navy-700";
  return (
    <div className="fixed inset-x-0 bottom-0 z-40 border-t border-line bg-white/95 pb-[env(safe-area-inset-bottom)] backdrop-blur lg:hidden">
      <div className="mx-auto flex max-w-7xl items-center gap-2 px-4 py-2.5">
        {phone && (
          <a href={`tel:${phone.replace(/[^\d+]/g, "")}`} className="flex flex-1 items-center justify-center gap-1.5 rounded-xl bg-primary-600 px-4 py-2.5 text-sm font-bold text-white">
            <Phone className="size-4" /> Call
          </a>
        )}
        {website && (
          <a href={website} target="_blank" rel="noopener noreferrer" className="flex flex-1 items-center justify-center gap-1.5 rounded-xl border border-line bg-white px-4 py-2.5 text-sm font-bold text-navy-900">
            <Globe className="size-4" /> Website
          </a>
        )}
        {wa && <a href={`https://wa.me/${wa}`} target="_blank" rel="noopener noreferrer" aria-label="WhatsApp" className={iconBtn}><MessageCircle className="size-4 text-emerald-600" /></a>}
        <a href={directions} target="_blank" rel="noopener noreferrer" aria-label="Directions" className={iconBtn}><Navigation className="size-4" /></a>
        <button type="button" onClick={share} aria-label="Share" className={iconBtn}><Share2 className="size-4" /></button>
      </div>
      {copied && <p className="pb-2 text-center text-xs font-semibold text-emerald-700">Link copied</p>}
    </div>
  );
}
'@
Write-Utf8 "src/components/profile/mobile-action-bar.tsx" $bar

$similar = @'
import Image from "next/image";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function SimilarBusinesses({
  businessId, categorySlug, categoryName,
}: { businessId: string; categorySlug: string | null; categoryName: string | null }) {
  if (!categorySlug) return null;
  const supabase = await createClient();
  const { data: rows } = await supabase
    .from("businesses")
    .select("name,slug,cover_image_url,logo_url,category:business_categories!inner(name,slug),locations:business_locations(city,state_region,is_primary)")
    .eq("category.slug", categorySlug)
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .neq("id", businessId)
    .limit(3);
  const items = (rows ?? []) as any[];
  if (!items.length) return null;
  return (
    <section aria-label="Similar businesses" className="mt-8">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">Similar businesses</h2>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        {items.map((r) => {
          const loc = ((r.locations as any[]) ?? []).find((l) => l.is_primary) ?? ((r.locations as any[]) ?? [])[0];
          const place = loc ? [loc.city, loc.state_region].filter(Boolean).join(", ") : null;
          return (
            <Link key={r.slug} href={`/${r.slug}`}>
              <Card className="overflow-hidden transition-shadow hover:shadow-md">
                <div className="relative h-28 bg-navy-900">
                  {r.cover_image_url && <Image src={r.cover_image_url} alt="" fill className="object-cover" sizes="(max-width:640px) 100vw, 25vw" />}
                </div>
                <div className="p-3">
                  <p className="line-clamp-1 text-sm font-bold text-navy-900">{r.name}</p>
                  <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{categoryName}{place ? " \u00B7 " + place : ""}</p>
                </div>
              </Card>
            </Link>
          );
        })}
      </div>
    </section>
  );
}
'@
Write-Utf8 "src/components/profile/similar-businesses.tsx" $similar

# ---------- 3) seo-rich.ts guard (no aggregateRating with ratingValue 0) ----------
$seo = [System.IO.File]::ReadAllText($seoPath)
$oldGuard = 'if (i.reviewCount > 0) node.aggregateRating'
$newGuard = 'if (i.reviewCount > 0 && i.rating > 0) node.aggregateRating'
if ($seo.Contains($oldGuard)) {
  Write-Utf8 $seoPath $seo.Replace($oldGuard, $newGuard)
} elseif ($seo.Contains($newGuard)) {
  Write-Host "  seo-rich.ts already patched" -ForegroundColor Yellow
} else {
  Write-Host "  WARNING: aggregateRating guard not found in seo-rich.ts - patch manually" -ForegroundColor Red
}

# ---------- 4) page.tsx (full Profile V2) ----------
$page = @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import { MessageSquare } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { recordEvent } from "@/lib/analytics";
import { businessMetadata, siteUrl } from "@/lib/seo";
import { getMySavedBusinessIds, getMyFollowedBusinessIds } from "@/lib/customer/actions";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { richBusinessJsonLd, breadcrumbJsonLd } from "@/lib/seo-rich";
import { ProfileActions } from "./actions";
import { ShareButton } from "./share-button";
import { MarkSeen } from "@/components/mark-seen";
import { ReviewForm } from "./review-form";
import { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours, hoursAre247 } from "./profile-maps-shell";
import { ProfileTabs, type ProfileTab } from "@/components/profile/profile-tabs";
import { AtAGlance } from "@/components/profile/at-a-glance";
import { RatingSummary } from "@/components/profile/rating-summary";
import { ClaimCta } from "@/components/profile/claim-cta";
import { ContactCard } from "@/components/profile/contact-card";
import { MobileActionBar } from "@/components/profile/mobile-action-bar";
import { SimilarBusinesses } from "@/components/profile/similar-businesses";

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses")
    .select("name,slug,tagline,description,meta_description,logo_url,cover_image_url,verification_status,business_categories(name)")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved").maybeSingle();
  if (!b) return { title: "Business not found" };
  const cat = (b.business_categories as { name?: string } | null)?.name ?? null;
  return businessMetadata({
    name: b.name, slug: b.slug, tagline: b.tagline, description: b.description,
    metaDescription: b.meta_description, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    categoryName: cat, verified: b.verification_status === "verified",
  });
}

const BUSINESS_SELECT = `
  id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status, services, industries, google_rating, google_review_count, google_maps_url, research_sources, research_notes, image_source_url, last_researched_at, gallery_urls,
  verification_status, moderation_status, publication_status, meta_description,
  category:business_categories(id, name, slug),
  locations:business_locations(
    id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude, is_primary
  ),
  keywords:business_keywords(keyword),
  hours:operating_hours(weekday, opens_at, closes_at, is_closed),
  social:social_links(platform, url)
`;

export default async function BusinessProfilePage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const user = await getCurrentUser();
  const isAdmin = await getIsAdmin(user);

  const { data: published } = await supabase
    .from("businesses")
    .select(`
      id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status, services, industries, google_rating, google_review_count, google_maps_url, research_sources, research_notes, image_source_url, last_researched_at, gallery_urls,
      verification_status, moderation_status, publication_status, meta_description,
      category:business_categories(id, name, slug),
      primary_location:business_locations!inner(
        id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude
      ),
      keywords:business_keywords(keyword),
      hours:operating_hours(weekday, opens_at, closes_at, is_closed),
      social:social_links(platform, url)
    `)
    .eq("slug", slug)
    .eq("primary_location.is_primary", true)
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved")
    .maybeSingle();

  let b: any = published;
  let previewMode: "admin" | "owner" | null = null;

  if (!b && user) {
    const { data: visible } = await supabase
      .from("businesses").select("id, owner_id").eq("slug", slug).maybeSingle();
    if (visible && (visible.owner_id === user.id || isAdmin)) {
      const { data: full } = await supabase.from("businesses").select(BUSINESS_SELECT).eq("id", visible.id).maybeSingle();
      if (full) {
        const locs = (full.locations as any[]) ?? [];
        const primary = locs.find((l) => l.is_primary) ?? locs[0] ?? null;
        b = { ...full, primary_location: primary ? [primary] : [] } as any;
        previewMode = visible.owner_id === user.id ? "owner" : "admin";
      }
    }
  }

  if (!b) notFound();
  if ((b.publication_status !== "published" || b.moderation_status !== "approved") && !previewMode) notFound();

  const loc = (b.primary_location as any[])[0];
  const { data: hasVerifiedBadge } = loc?.id
    ? await (supabase as any).rpc("location_has_entitlement", { loc_id: loc.id, entitlement_key: "verified_badge" })
    : { data: false };
  const keywords = (b.keywords as any[]).map((k: any) => k.keyword);
  const hours = b.hours as any[];
  const social = b.social as any[];
  const is247 = hoursAre247(hours);
  const claimed = b.claim_status === "claimed" || b.claim_status === "verified";

  // Profile V2 extra fields - tolerant query so the page works before the migration runs.
  const { data: extras } = await supabase
    .from("businesses").select("whatsapp, founded_year, highlights").eq("id", b.id).maybeSingle();
  const whatsapp: string | null = (extras as any)?.whatsapp ?? null;
  const foundedYear: number | null = (extras as any)?.founded_year ?? null;
  const highlights: string[] = Array.isArray((extras as any)?.highlights) ? (extras as any).highlights : [];

  const { data: products } = await supabase
    .from("products").select("*").eq("business_id", b.id).eq("is_active", true).order("sort_order");
  const { data: media } = await supabase
    .from("business_media").select("*").eq("business_id", b.id).order("sort_order");

  // Reviews: count + list. If the author embed fails (FK issue), fall back instead of
  // silently showing "No reviews yet" while the count says otherwise.
  const reviewsBase = "id,rating,title,body,created_at";
  const { count: reviewCount } = await supabase
    .from("reviews").select("*", { count: "exact", head: true }).eq("business_id", b.id).eq("moderation_status", "approved");
  let reviewRowsRaw: any[] | null = null;
  {
    const { data, error } = await supabase.from("reviews")
      .select(reviewsBase + ",author:profiles(full_name)")
      .eq("business_id", b.id).eq("moderation_status", "approved")
      .order("created_at", { ascending: false }).limit(20);
    if (error) {
      console.error("[profile] review author embed failed:", error.message);
      const retry = await supabase.from("reviews").select(reviewsBase)
        .eq("business_id", b.id).eq("moderation_status", "approved")
        .order("created_at", { ascending: false }).limit(20);
      reviewRowsRaw = retry.data;
    } else {
      reviewRowsRaw = data;
    }
  }
  const reviewRows = (reviewRowsRaw ?? []) as { id: string; rating: number; title: string | null; body: string; created_at: string; author?: { full_name: string | null }[] | null }[];

  // True average + distribution from ALL approved ratings (not just the fetched 20).
  const { data: allRatings } = await supabase
    .from("reviews").select("rating").eq("business_id", b.id).eq("moderation_status", "approved");
  const ratings = ((allRatings ?? []) as { rating: number }[]).map((r) => r.rating);
  const totalRatings = ratings.length || reviewCount || reviewRows.length;
  const avgRating = ratings.length
    ? Math.round((ratings.reduce((a, r) => a + r, 0) / ratings.length) * 10) / 10
    : (reviewRows.length ? Math.round((reviewRows.reduce((a, r) => a + r.rating, 0) / reviewRows.length) * 10) / 10 : 0);
  const ratingCounts: Record<number, number> = { 1: 0, 2: 0, 3: 0, 4: 0, 5: 0 };
  for (const r of ratings) ratingCounts[Math.min(5, Math.max(1, Math.round(r)))]++;

  // Owner replies - tolerant (column may not exist before migration).
  const { data: replyRows } = await supabase
    .from("reviews").select("id,owner_reply").eq("business_id", b.id).not("owner_reply", "is", null);
  const replyMap: Record<string, string> = {};
  for (const r of (replyRows ?? []) as any[]) if (r.owner_reply) replyMap[r.id] = r.owner_reply;

  const saved = await getMySavedBusinessIds();
  const followed = await getMyFollowedBusinessIds();
  const isSaved = saved.has(b.id);
  const isFollowing = followed.has(b.id);

  if (!previewMode) {
    await recordEvent({ businessId: b.id, eventType: "view", request: { ip: null, userAgent: null }, referrer: null });
  }

  const galleryImages = [
    ...(media ?? []).map((m: any) => ({ src: m.public_url, alt: m.title ?? b.name, caption: m.caption })),
    ...(((b.gallery_urls ?? []) as string[]).map((u: string) => ({ src: u, alt: b.name, caption: null as string | null }))),
  ];
  const richLd = richBusinessJsonLd({
    name: b.name, slug: b.slug, description: b.description, tagline: b.tagline,
    phone: b.primary_phone, website: b.website, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    addressLine1: loc.address_line1, city: loc.city, state: loc.state_region,
    postalCode: loc.postal_code, country: loc.country_code,
    latitude: loc.latitude, longitude: loc.longitude,
    categoryName: (b.category as any)?.name ?? null,
    categorySlug: (b.category as any)?.slug ?? null,
    galleryUrls: galleryImages.map((g) => g.src),
    publicPhones: Array.isArray(b.public_phones) ? b.public_phones : [],
    publicEmails: Array.isArray(b.public_emails) ? b.public_emails : [],
    googleMapsUrl: b.google_maps_url ?? null,
    keywords, sameAs: social.map((s: any) => s.url),
    rating: avgRating, reviewCount: totalRatings,
    reviews: reviewRows.slice(0, 5).map((r) => ({ author: r.author?.[0]?.full_name ?? "Reviewer", rating: r.rating, title: r.title, body: r.body, date: r.created_at })),
    hours: hours.map((h: any) => ({ weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed })),
  });
  const breadcrumbLd = breadcrumbJsonLd([
    { name: "Home", path: "/" },
    { name: "Categories", path: "/categories" },
    ...((b.category as any) ? [{ name: (b.category as any).name, path: `/categories#${(b.category as any).slug}` }] : []),
    { name: b.name, path: `/${b.slug}` },
  ]);

  const addressText = loc ? [loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ") : null;
  const publicPhones: string[] = Array.isArray(b.public_phones) ? b.public_phones : [];
  const publicEmails: string[] = Array.isArray(b.public_emails) ? b.public_emails : [];
  const hasProducts = (products ?? []).length > 0;
  const hasServices = (Array.isArray(b.services) && b.services.length > 0) || (Array.isArray(b.industries) && b.industries.length > 0);
  const tabs: ProfileTab[] = [
    { id: "overview", label: "Overview" },
    ...(hasServices ? [{ id: "services", label: "Services" }] : []),
    ...(hasProducts ? [{ id: "products", label: "Products" }] : []),
    ...(galleryImages.length ? [{ id: "photos", label: "Photos" }] : []),
    { id: "reviews", label: "Reviews" },
    ...(b.description ? [{ id: "about", label: "About" }] : []),
  ];
  const contactProps = {
    phone: b.primary_phone as string | null, publicPhones, publicEmails,
    website: b.website as string | null, whatsapp, address: addressText,
    socials: social as { platform: string; url: string }[],
    directorySource: (b.directory_source as string | null) ?? null,
    directorySourceUrl: (b.directory_source_url as string | null) ?? null,
  };

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(richLd) }} />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(breadcrumbLd) }} />
      <link rel="canonical" href={siteUrl(`/${b.slug}`)} />
      <MarkSeen slug={b.slug} />

      <div className="border-b border-line bg-soft">
        <div className="mx-auto max-w-7xl px-4 py-3 text-xs text-navy-600 lg:px-6">
          <Link href="/" className="hover:text-brand-700">Home</Link>
          <span className="mx-1">/</span>
          <Link href="/categories" className="hover:text-brand-700">Categories</Link>
          {(b.category as any) && (
            <>
              <span className="mx-1">/</span>
              <Link href={`/categories#${(b.category as any).slug}`} className="hover:text-brand-700">{(b.category as any).name}</Link>
            </>
          )}
          <span className="mx-1">/</span>
          <span className="text-navy-900">{b.name}</span>
        </div>
      </div>

      {previewMode && (
        <div className="border-b border-accent-400/40 bg-accent-400/15 px-4 py-2 text-center text-sm text-navy-700">
          {previewMode === "admin" ? "Admin preview - this business is not publicly visible yet." : "Preview mode - your business is pending admin review and is not publicly visible yet."}
        </div>
      )}

      <div className="mx-auto max-w-7xl px-4 pt-6 pb-24 lg:grid lg:grid-cols-[minmax(0,1fr)_320px] lg:gap-8 lg:px-6 lg:pb-8">
        <div className="space-y-6">
          <div id="overview" className="scroll-mt-20 -mx-4 overflow-hidden bg-white sm:mx-0 sm:rounded-2xl sm:border sm:border-line">
            <MapsStyleHeader
              name={b.name} logoUrl={b.logo_url} coverUrl={b.cover_image_url}
              verified={b.verification_status === "verified" && hasVerifiedBadge === true}
              categoryName={(b.category as any)?.name ?? null}
              city={loc?.city ?? null} stateRegion={loc?.state_region ?? null}
              rating={avgRating} reviewCount={totalRatings}
              googleRating={b.google_rating ? Number(b.google_rating) : null}
              googleReviewCount={b.google_review_count ? Number(b.google_review_count) : null}
              is247={is247} claimed={claimed}
            />
            <div className="px-4 pt-4 pb-2">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>
            {keywords.length > 0 && (
              <div className="flex flex-wrap gap-1.5 px-4 pb-4 pt-2">
                {keywords.map((k) => (<span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>))}
              </div>
            )}
          </div>

          {!claimed && <ClaimCta slug={b.slug} claimStatus={b.claim_status ?? null} />}

          <ProfileTabs tabs={tabs} />

          <AtAGlance foundedYear={foundedYear} highlights={highlights} />

          {b.description && (
            <section id="about" className="scroll-mt-20">
              <h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2>
              <p className="whitespace-pre-line text-sm leading-6 text-navy-700">{b.description}</p>
            </section>
          )}

          {hasServices && (
            <section id="services" className="scroll-mt-20 space-y-4">
              {Array.isArray(b.services) && b.services.length > 0 && (
                <div>
                  <h2 className="mb-2 text-sm font-extrabold text-navy-900">Services &amp; Specialisations</h2>
                  <ul className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                    {b.services.map((s: string) => (
                      <li key={s} className="flex items-start gap-2 text-sm text-navy-700">
                        <span className="mt-1 size-1.5 shrink-0 rounded-full bg-primary-600" />{s}
                      </li>
                    ))}
                  </ul>
                </div>
              )}
              {Array.isArray(b.industries) && b.industries.length > 0 && (
                <div>
                  <h2 className="mb-2 text-sm font-extrabold text-navy-900">Industries Served</h2>
                  <div className="flex flex-wrap gap-1.5">
                    {b.industries.map((i: string) => (<span key={i} className="rounded-full bg-soft px-2.5 py-1 text-xs font-semibold text-navy-700">{i}</span>))}
                  </div>
                </div>
              )}
            </section>
          )}

          <section className="rounded-xl border border-line bg-white p-4 lg:hidden">
            <h2 className="mb-3 text-sm font-extrabold text-navy-900">Contact</h2>
            <ContactCard {...contactProps} />
          </section>

          {hasProducts && (
            <section id="products" className="scroll-mt-20">
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Products &amp; Deals</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                {(products ?? []).map((p: any) => (
                  <Card key={p.id} className="overflow-hidden">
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
                      {p.external_link && (
                        <a href={p.external_link} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "mt-2")}>View deal</a>
                      )}
                    </div>
                  </Card>
                ))}
              </div>
            </section>
          )}

          {galleryImages.length > 0 && (
            <section id="photos" className="scroll-mt-20 -mx-4 sm:mx-0">
              <MapsStylePhotos images={galleryImages} />
            </section>
          )}

          <div className="rounded-xl border border-line bg-white p-4 lg:hidden">
            <MapsStyleInfoHours verified={b.verification_status === "verified" && hasVerifiedBadge === true} claimStatus={b.claim_status ?? null} hours={hours} />
            {loc?.latitude && loc?.longitude && (
              <div className="mt-4 overflow-hidden rounded-xl border border-line">
                <div className="h-48"><MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} /></div>
                <a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "m-3")}>Get directions</a>
              </div>
            )}
          </div>

          <section id="reviews" className="scroll-mt-20">
            <div className="mb-3 flex items-center justify-between">
              <h2 className="flex items-center gap-1 text-sm font-extrabold text-navy-900">
                <MessageSquare className="size-4 text-primary-600" /> Reviews ({totalRatings})
              </h2>
              <ButtonLink href={user ? "#write-review" : `/login?next=/${b.slug}`} variant="outlinePrimary" size="sm">Write a review</ButtonLink>
            </div>
            <RatingSummary average={avgRating} total={totalRatings} counts={ratingCounts} />
            {user ? <div id="write-review" className="mb-4"><ReviewForm businessId={b.id} /></div> : (
              <p className="mb-4 rounded-lg bg-soft p-3 text-xs text-navy-600">
                Please <a href={`/login?next=/${b.slug}`} className="font-semibold text-primary-700">sign in</a> to write a review.
              </p>
            )}
            {reviewRows.length === 0 ? (
              <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No reviews yet. Be the first.</p>
            ) : (
              <div className="space-y-3">
                {reviewRows.map((r) => (
                  <Card key={r.id} className="p-4">
                    <div className="flex items-center justify-between">
                      <p className="text-sm font-bold text-navy-900">{r.author?.[0]?.full_name ?? "Reviewer"}</p>
                      <Stars rating={r.rating} />
                    </div>
                    {r.title && <p className="mt-1 text-sm font-semibold text-navy-900">{r.title}</p>}
                    <p className="mt-1 whitespace-pre-line text-sm text-navy-700">{r.body}</p>
                    {replyMap[r.id] && (
                      <div className="mt-3 rounded-lg bg-soft p-3">
                        <p className="text-xs font-bold text-navy-900">Response from the owner</p>
                        <p className="mt-1 whitespace-pre-line text-sm text-navy-700">{replyMap[r.id]}</p>
                      </div>
                    )}
                  </Card>
                ))}
              </div>
            )}
          </section>

          {Array.isArray(b.research_sources) && b.research_sources.length > 0 && (
            <section className="rounded-xl border border-line bg-white p-4">
              <h2 className="mb-2 text-sm font-extrabold text-navy-900">Verified Sources</h2>
              <ul className="space-y-1 text-sm">
                {b.research_sources.map((s: any, i: number) => (
                  <li key={i}>
                    <a href={s.url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline break-all">{s.label || s.url}</a>
                  </li>
                ))}
              </ul>
              {b.last_researched_at && <p className="mt-2 text-xs text-navy-500">Last researched: {new Date(b.last_researched_at).toLocaleDateString()}</p>}
              {previewMode && b.research_notes && (
                <p className="mt-2 rounded-lg bg-accent-400/15 p-3 text-xs leading-5 text-navy-600">Internal notes (owner/admin only): {b.research_notes}</p>
              )}
            </section>
          )}

          <SimilarBusinesses businessId={b.id} categorySlug={(b.category as any)?.slug ?? null} categoryName={(b.category as any)?.name ?? null} />
        </div>

        <aside className="hidden space-y-4 lg:block" aria-label="Business sidebar">
          <Card className="p-5">
            <p className="mb-3 text-sm font-extrabold text-navy-900">Contact</p>
            <ContactCard {...contactProps} />
          </Card>

          <Card className="p-5">
            <MapsStyleInfoHours verified={b.verification_status === "verified" && hasVerifiedBadge === true} claimStatus={b.claim_status ?? null} hours={hours} />
          </Card>

          {loc?.latitude && loc?.longitude && (
            <Card className="overflow-hidden">
              <div className="h-56"><MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} /></div>
              <div className="flex gap-2 p-3">
                <a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "flex-1")}>Get directions</a>
                <ShareButton slug={b.slug} />
              </div>
            </Card>
          )}
        </aside>
      </div>

      <MobileActionBar name={b.name} phone={b.primary_phone} website={b.website} whatsapp={whatsapp} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
    </>
  );
}

function MapEmbed({ lat, lng, name }: { lat: number; lng: number; name: string }) {
  return (
    <iframe
      title={`Map of ${name}`}
      width="100%" height="100%"
      style={{ border: 0 }}
      loading="lazy"
      src={`https://www.openstreetmap.org/export/embed.html?bbox=${lng - 0.01},${lat - 0.01},${lng + 0.01},${lat + 0.01}&layer=mapnik&marker=${lat},${lng}`}
    />
  );
}
'@
Write-Utf8 $pagePath $page

# ---------- 5) SQL migration + OrizzonCart data ----------
$migration = @'
-- Profile V2: additive, idempotent. Run in Supabase SQL Editor.
alter table public.businesses add column if not exists whatsapp text;
alter table public.businesses add column if not exists founded_year integer;
alter table public.businesses add column if not exists highlights text[] not null default '{}';
alter table public.reviews add column if not exists owner_reply text;
alter table public.reviews add column if not exists owner_replied_at timestamptz;
'@
Write-Utf8 "supabase/migrations/20261223_profile_v2.sql" $migration

$data = @'
-- OrizzonCart Marketplace data upgrades. EDIT the TODO values first, then run.
-- 1) Business extras (replace with your REAL numbers)
update public.businesses set
  whatsapp = '+2348035550120',          -- TODO: your real WhatsApp number
  founded_year = 2026,
  highlights = array['120+ verified stores','Ships nationwide','Responds in ~1 hour'],
  meta_description = 'OrizzonCart Marketplace - shop verified Nigerian stores across fashion, electronics, beauty and home essentials. Discover deals and order via WhatsApp.'
where slug = 'orizzoncart-marketplace-2';

-- 2) Open 24 hours (online marketplace)
delete from public.operating_hours
where business_id = (select id from public.businesses where slug = 'orizzoncart-marketplace-2');
insert into public.operating_hours (business_id, weekday, opens_at, closes_at, is_closed)
select id, d, '00:00', '23:59', false
from public.businesses, generate_series(0, 6) as d
where slug = 'orizzoncart-marketplace-2';

-- 3) Fix the phone (TODO: replace with the real number, international format)
-- update public.businesses set primary_phone = '+234 803 555 0120' where slug = 'orizzoncart-marketplace-2';
'@
Write-Utf8 "supabase/profile-v2-orizzoncart-data.sql" $data

# ---------- 6) .gitignore + mojibake scan ----------
$gi = if (Test-Path ".gitignore") { [System.IO.File]::ReadAllText(".gitignore") } else { "" }
if ($gi -notmatch "(?m)^\.backups/") { Write-Utf8 ".gitignore" ($gi.TrimEnd() + "`n.backups/`n") }

Write-Host "`nScanning src for remaining mojibake (U+00C2)..." -ForegroundColor Cyan
$hits = Get-ChildItem src -Recurse -Include *.ts, *.tsx | Select-String -Pattern ([string][char]0xC2)
if ($hits) { $hits | ForEach-Object { Write-Host ("  " + $_.Path + ":" + $_.LineNumber) -ForegroundColor Yellow } }
else { Write-Host "  clean - no mojibake left in src" -ForegroundColor Green }

Write-Host "`nDONE. Next steps:" -ForegroundColor Cyan
Write-Host "  1. Supabase SQL Editor: run supabase/migrations/20261223_profile_v2.sql"
Write-Host "  2. Edit TODOs in supabase/profile-v2-orizzoncart-data.sql, then run it too"
Write-Host "  3. npm run dev  -> check /orizzoncart-marketplace-2 and /fairtex-nigeria-limited"
Write-Host "  4. npx tsc --noEmit   (type check)"
Write-Host "  5. git add -A ; git commit -m 'feat(profile): Profile V2 - approved design + audit fixes'"