$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Put($path, $text) {
  $p = Join-Path (Get-Location) $path; $d = Split-Path $p -Parent
  if ($d) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [IO.File]::WriteAllText($p, $text, $utf8); Write-Host "wrote $path"
}

# ---- Public profile with admin/owner preview + share fix ----
Put 'src/app/(public)/biz/[slug]/page.tsx' @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import {
  ArrowLeft, BadgeCheck, Clock, Globe, Heart, MapPin, MessageSquare,
  Phone, Star, UserPlus,
} from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { recordEvent } from "@/lib/analytics";
import { businessMetadata, localBusinessJsonLd, siteUrl } from "@/lib/seo";
import { getMySavedBusinessIds, getMyFollowedBusinessIds } from "@/lib/customer/actions";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { Badge, ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import { ProfileActions } from "./actions";
import { ShareButton } from "./share-button";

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

export default async function BusinessProfilePage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const user = await getCurrentUser();
  const isAdmin = await getIsAdmin(user);

  const { data: published } = await supabase
    .from("businesses")
    .select(`
      id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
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

  let b = published;
  let previewMode: "admin" | "owner" | null = null;

  if (!b && user) {
    const { data: visible } = await supabase
      .from("businesses").select("id, owner_id").eq("slug", slug).maybeSingle();
    if (visible && (visible.owner_id === user.id || isAdmin)) {
      const { data: full } = await supabase
        .from("businesses")
        .select(`
          id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
          verification_status, moderation_status, publication_status, meta_description,
          category:business_categories(id, name, slug),
          locations:business_locations(
            id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude, is_primary
          ),
          keywords:business_keywords(keyword),
          hours:operating_hours(weekday, opens_at, closes_at, is_closed),
          social:social_links(platform, url)
        `)
        .eq("id", visible.id).maybeSingle();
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
  const keywords = (b.keywords as any[]).map((k: any) => k.keyword);
  const hours = b.hours as any[];
  const social = b.social as any[];

  const { data: products } = await supabase
    .from("products").select("*").eq("business_id", b.id).eq("is_active", true).order("sort_order");
  const { data: media } = await supabase
    .from("business_media").select("*").eq("business_id", b.id).order("sort_order");
  const { data: reviews } = await supabase
    .from("reviews").select("id,rating,title,body,created_at,author:profiles(full_name)").eq("business_id", b.id).eq("moderation_status", "approved").order("created_at", { ascending: false }).limit(20);

  const saved = await getMySavedBusinessIds();
  const followed = await getMyFollowedBusinessIds();
  const isSaved = saved.has(b.id);
  const isFollowing = followed.has(b.id);

  if (!previewMode) {
    await recordEvent({
      businessId: b.id, eventType: "view",
      request: { ip: null, userAgent: null }, referrer: null,
    });
  }

  const jsonLd = localBusinessJsonLd({
    name: b.name, slug: b.slug, description: b.description, tagline: b.tagline,
    phone: b.primary_phone, website: b.website, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    addressLine1: loc.address_line1, city: loc.city, state: loc.state_region,
    postalCode: loc.postal_code, country: loc.country_code,
    latitude: loc.latitude, longitude: loc.longitude,
    hours: hours.map((h: any) => ({ weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed })),
  });

  const galleryImages = (media ?? []).map((m: any) => ({ src: m.public_url, alt: m.title ?? b.name, caption: m.caption }));
  const reviewRows = (reviews ?? []) as { id: string; rating: number; title: string | null; body: string; created_at: string; author: { full_name: string | null }[] | null }[];
  const avgRating = reviewRows.length ? Math.round((reviewRows.reduce((a, r) => a + r.rating, 0) / reviewRows.length) * 10) / 10 : 0;

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
      <link rel="canonical" href={siteUrl(`/biz/${b.slug}`)} />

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

      <div className="mx-auto max-w-7xl px-4 py-6 lg:grid lg:grid-cols-[minmax(0,1fr)_320px] lg:gap-8 lg:px-6">
        <div className="space-y-6">
          <div className="relative h-40 overflow-hidden rounded-xl bg-navy-900 md:h-60">
            {b.cover_image_url ? (
              <Image src={b.cover_image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 70vw" />
            ) : (
              <div className="absolute inset-0 bg-gradient-to-br from-brand-600 via-primary-600 to-navy-900" aria-hidden />
            )}
            {b.logo_url && (
              <div className="absolute -bottom-10 left-4 size-20 overflow-hidden rounded-xl border-4 border-white bg-white shadow-lg md:-bottom-12 md:size-24">
                <img src={b.logo_url} alt={`${b.name} logo`} className="size-full object-cover" />
              </div>
            )}
          </div>

          <div className={b.logo_url ? "pt-12 md:pt-14" : ""}>
            <div className="flex items-start justify-between gap-3">
              <div>
                <div className="flex items-center gap-2">
                  <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{b.name}</h1>
                  {b.verification_status === "verified" && (<Badge tone="brand"><BadgeCheck className="size-3" /> Verified</Badge>)}
                </div>
                {b.tagline && <p className="mt-1 text-sm text-navy-600 md:text-base">{b.tagline}</p>}
                <div className="mt-2 flex flex-wrap items-center gap-3 text-sm text-navy-600">
                  {(b.category as any) && (<span className="rounded-full bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">{(b.category as any).name}</span>)}
                  {reviewRows.length > 0 && <Stars rating={avgRating} reviewsLabel={String(reviewRows.length)} />}
                  {loc && (<span className="flex items-center gap-1"><MapPin className="size-4 text-primary-600" aria-hidden />{[loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</span>)}
                </div>
              </div>
            </div>

            <div className="mt-5">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>

            {b.description && (
              <section className="mt-6">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2>
                <p className="whitespace-pre-line text-sm leading-6 text-navy-700">{b.description}</p>
              </section>
            )}

            {keywords.length > 0 && (
              <div className="mt-4 flex flex-wrap gap-1.5">
                {keywords.map((k) => (<span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>))}
              </div>
            )}
          </div>

          {galleryImages.length > 0 && (
            <section>
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Photos</h2>
              <BusinessGallery images={galleryImages} />
            </section>
          )}

          {(products ?? []).length > 0 && (
            <section>
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Products &amp; Services</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                {(products ?? []).map((p: any) => (
                  <Card key={p.id} className="overflow-hidden">
                    {p.image_url && (<div className="relative h-24"><Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" /></div>)}
                    <div className="p-3">
                      <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
                      {typeof p.price === "number" && p.price > 0 && (<p className="mt-0.5 text-xs font-semibold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>)}
                      {p.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{p.description}</p>}
                      {p.external_link && (<a href={p.external_link} target="_blank" rel="noopener" className="mt-2 inline-block text-xs font-semibold text-primary-700">Inquire</a>)}
                    </div>
                  </Card>
                ))}
              </div>
            </section>
          )}

          {hours.length > 0 && (
            <section>
              <h2 className="mb-3 flex items-center gap-1 text-sm font-extrabold text-navy-900"><Clock className="size-4 text-primary-600" /> Hours</h2>
              <div className="rounded-lg border border-line p-3 text-sm">
                {["Sun","Mon","Tue","Wed","Thu","Fri","Sat"].map((d, i) => {
                  const h = hours.find((x: any) => x.weekday === i);
                  return (
                    <div key={i} className="flex items-center justify-between border-b border-line py-1 last:border-0">
                      <span className="w-12 text-xs font-semibold text-navy-700">{d}</span>
                      <span className="text-xs text-navy-600">{h?.is_closed || !h?.opens_at ? "Closed" : `${h.opens_at.slice(0,5)} - ${h.closes_at.slice(0,5)}`}</span>
                    </div>
                  );
                })}
              </div>
            </section>
          )}

          <section>
            <div className="mb-3 flex items-center justify-between">
              <h2 className="flex items-center gap-1 text-sm font-extrabold text-navy-900"><MessageSquare className="size-4 text-primary-600" /> Reviews ({reviewRows.length})</h2>
              <ButtonLink href={user ? `#write-review` : `/login?next=/biz/${b.slug}`} variant="outlinePrimary" size="sm">Write a review</ButtonLink>
            </div>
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
                  </Card>
                ))}
              </div>
            )}
          </section>
        </div>

        <aside className="hidden space-y-4 lg:block" aria-label="Business sidebar">
          <Card className="p-5">
            <p className="mb-3 text-sm font-extrabold text-navy-900">Contact</p>
            <div className="space-y-2 text-sm">
              {b.primary_phone && (<a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>)}
              {b.website && (<a href={b.website} target="_blank" rel="noopener" className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Globe className="size-4 text-primary-600" /> {new URL(b.website).host}</a>)}
              {loc && (<p className="flex items-start gap-2 text-navy-700"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />{[loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</p>)}
            </div>
            {social.length > 0 && (
              <div className="mt-3 flex flex-wrap gap-2 border-t border-line pt-3">
                {social.map((s: any, i: number) => (<a key={i} href={s.url} target="_blank" rel="noopener" className="rounded-lg bg-soft px-2 py-1 text-xs font-semibold capitalize text-navy-700 hover:bg-primary-50 hover:text-primary-700">{s.platform}</a>))}
              </div>
            )}
          </Card>

          {loc?.latitude && loc?.longitude && (
            <Card className="overflow-hidden">
              <div className="h-56"><MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} /></div>
              <div className="flex gap-2 p-3">
                <a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener" className={buttonClasses("primary", "sm", "flex-1")}>Get directions</a>
                <ShareButton slug={b.slug} />
              </div>
            </Card>
          )}
        </aside>
      </div>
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

# ---- Complete payment button ----
Put 'src/app/(dashboard)/dashboard/businesses/complete-payment-button.tsx' @'
"use client";
import { useState } from "react";
import { CreditCard } from "lucide-react";
import { retryListingPayment } from "@/lib/business/actions";
import { buttonClasses } from "@/components/ui";
export function CompletePaymentButton({ businessId }: { businessId: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  async function start() {
    if (busy) return;
    setBusy(true); setError(null);
    try {
      const r = await retryListingPayment(businessId);
      if (r.ok && r.paymentUrl) { window.location.assign(r.paymentUrl); return; }
      setError(r.error || "Could not start checkout.");
    } catch { setError("Could not start checkout. Please try again."); }
    finally { setBusy(false); }
  }
  return (
    <div className="flex flex-col gap-1">
      <button type="button" onClick={start} disabled={busy} className={buttonClasses("primary", "sm")}>
        <CreditCard className="size-4" /> {busy ? "Starting checkout..." : "Complete payment"}
      </button>
      {error && <p className="text-xs text-red-600">{error}</p>}
    </div>
  );
}
'@

# ---- My Businesses page with payment banner + retry ----
Put 'src/app/(dashboard)/dashboard/businesses/page.tsx' @'
import type { Metadata } from "next";
import Link from "next/link";
import { PlusCircle, ExternalLink } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, Badge } from "@/components/ui";
import { CompletePaymentButton } from "./complete-payment-button";

export const metadata: Metadata = { title: "My Businesses" };

const PAYMENT_BANNERS: Record<string, { tone: "success" | "accent" | "danger"; text: string }> = {
  received: { tone: "success", text: "Payment verified. Your business has been submitted for admin review." },
  processing: { tone: "accent", text: "Your payment is being confirmed. This page will reflect the verified status." },
  "not-completed": { tone: "accent", text: "Payment was not completed. You can restart checkout from your business below." },
  "not-verified": { tone: "danger", text: "We could not verify that payment with Flutterwave. If you were charged, contact support before retrying." },
  "verification-error": { tone: "danger", text: "Payment verification hit a temporary error. Please refresh or contact support if you were charged." },
};

export default async function MyBusinessesPage({ searchParams }: { searchParams: Promise<{ payment?: string }> }) {
  const user = await requireUser("/dashboard/businesses");
  const { payment } = await searchParams;
  const banner = payment ? PAYMENT_BANNERS[payment] : undefined;
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("id,name,slug,submission_status,verification_status,moderation_status,publication_status,created_at,logo_url,rejection_reason")
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });
  const { data: locations } = await supabase.from("business_locations").select("id,business_id,city,country_code");
  const locsByBiz = new Map<string, number>();
  (locations ?? []).forEach((l) => { locsByBiz.set(l.business_id, (locsByBiz.get(l.business_id) ?? 0) + 1); });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">{businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}</p>
        </div>
        <ButtonLink href="/dashboard/businesses/new"><PlusCircle className="size-4" /> Add a business</ButtonLink>
      </div>

      {banner && (
        <div role="status" className={banner.tone === "success" ? "rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800" : banner.tone === "danger" ? "rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-700" : "rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm text-amber-800"}>
          {banner.text}
        </div>
      )}

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">Submit your first business to appear on OrizzonSearch Business.</p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b) => {
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          const awaitingPayment = b.submission_status === "payment_pending";
          const inReview = b.submission_status === "submitted" && b.moderation_status === "pending_review";
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? (<img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />) : (<span className="text-lg font-bold">{b.name.charAt(0)}</span>)}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">{locsByBiz.get(b.id) ?? 0} location{(locsByBiz.get(b.id) ?? 0) === 1 ? "" : "s"}</p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    {awaitingPayment && <Badge tone="accent">payment pending</Badge>}
                    {inReview && <Badge tone="primary">in review</Badge>}
                    <Badge tone={b.moderation_status === "approved" ? "success" : b.moderation_status === "rejected" ? "danger" : "accent"}>{b.moderation_status.replaceAll("_", " ")}</Badge>
                    <Badge tone={published ? "success" : "neutral"}>{published ? "live" : "not published"}</Badge>
                  </div>
                  {b.moderation_status === "rejected" && b.rejection_reason && (
                    <div className="mt-3 rounded-lg border border-red-200 bg-red-50 p-3">
                      <p className="text-xs font-bold text-red-800">Reason for rejection</p>
                      <p className="mt-1 text-sm text-red-700">{b.rejection_reason}</p>
                    </div>
                  )}
                </div>
              </div>
              <div className="flex flex-wrap items-center gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">Manage</ButtonLink>
                {awaitingPayment && <CompletePaymentButton businessId={b.id} />}
                {published && (
                  <Link href={`/biz/${b.slug}`} className="inline-flex h-9 items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft"><ExternalLink className="size-4" /> View live</Link>
                )}
              </div>
            </Card>
          );
        })}
      </div>
    </div>
  );
}
'@

# ---- Append retry action to business actions ----
$ba = Join-Path (Get-Location) 'src/lib/business/actions.ts'
$retry = @'

export async function retryListingPayment(businessId: string): Promise<{ ok: boolean; message: string | null; error: string | null; paymentUrl?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address before payment." };
  const supabase = await createClient();
  const { data: biz } = await supabase.from("businesses").select("id, name, owner_id, submission_status").eq("id", businessId).maybeSingle();
  if (!biz || biz.owner_id !== user.id) return { ok: false, message: null, error: "Business not found." };
  if (biz.submission_status !== "payment_pending") return { ok: false, message: null, error: "This business does not have a pending listing payment." };
  const { data: loc } = await supabase.from("business_locations").select("id, country_code").eq("business_id", businessId).eq("is_primary", true).maybeSingle();
  const countryCode = loc?.country_code;
  if (!loc || !countryCode) return { ok: false, message: null, error: "Business location is missing a country." };
  const { data: fee } = await supabase.from("listing_fee_prices").select("id, currency_code, amount").eq("country_code", countryCode).eq("is_active", true).maybeSingle();
  if (!fee || Number(fee.amount) <= 0) return { ok: false, message: null, error: "A listing fee has not been configured for this country yet. Please contact support." };
  const { data: gateway } = await supabase.from("payment_gateways").select("id").eq("provider", "flutterwave").eq("country_code", countryCode).eq("is_enabled", true).maybeSingle();
  if (!gateway) return { ok: false, message: null, error: "Flutterwave is not enabled for this country yet." };
  const config = await getFlutterwaveConfig(countryCode);
  if (!config) return { ok: false, message: null, error: "Flutterwave credentials are not fully configured. Please contact support." };
  const txRef = `ORZ-LIST-${randomUUID()}`;
  let paymentUrl: string;
  try {
    const checkout = await initializeFlutterwavePayment(config, Number(fee.amount), fee.currency_code, user.email, txRef, `Listing fee for ${biz.name}`);
    paymentUrl = checkout.link;
    if (!paymentUrl) throw new Error("Invalid checkout link");
  } catch (e) { return { ok: false, message: null, error: `Could not start Flutterwave checkout: ${(e as Error).message}` }; }
  const { error: transactionError } = await supabase.from("transactions").insert({
    user_id: user.id, business_id: biz.id, business_location_id: loc.id, transaction_type: "listing_fee",
    gateway_id: gateway.id, gateway_transaction_id: txRef, amount: Number(fee.amount), currency: fee.currency_code,
    payment_status: "pending",
    metadata: { country_code: countryCode, listing_fee_price_id: fee.id, price_snapshot_amount: Number(fee.amount), currency_snapshot: fee.currency_code, retry: true },
  });
  if (transactionError) return { ok: false, message: null, error: `Could not create the payment record: ${transactionError.message}` };
  return { ok: true, message: "Redirecting to Flutterwave checkout.", error: null, paymentUrl };
}
'@
Add-Content -Path $ba -Value $retry -Encoding UTF8
Write-Host 'appended retryListingPayment'

Write-Host 'Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed - paste the errors above.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed - paste the errors above.' }
git add -A
git commit -m 'Add admin preview, payment retry and payment status banner'
git push
Write-Host 'DONE - pushed.'