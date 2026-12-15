import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import {
  ArrowLeft, BadgeCheck, Clock, Globe, Heart, MapPin, MessageSquare,
  Phone, Share2, Star, UserPlus,
} from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { recordEvent } from "@/lib/analytics";
import { businessMetadata, localBusinessJsonLd, siteUrl } from "@/lib/seo";
import { getMySavedBusinessIds, getMyFollowedBusinessIds } from "@/lib/customer/actions";
import { getCurrentUser } from "@/lib/auth/guards";
import { Badge, ButtonLink, Card, Stars } from "@/components/ui";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import { ProfileActions } from "./actions";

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

export default async function BusinessProfilePage({
  params, searchParams,
}: {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ pending?: string }>;
}) {
  const { slug } = await params;
  const { pending } = await searchParams;
  const supabase = await createClient();
  const user = await getCurrentUser();

  const { data: b } = await supabase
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

  const pendingMode =
    pending === "1" &&
    user &&
    b &&
    b.owner_id === user.id &&
    b.moderation_status !== "approved";

  if (!b) {
    if (user) {
      // Allow owner to preview their own pending business
      const { data: own } = await supabase
        .from("businesses").select("id,slug,owner_id,moderation_status").eq("slug", slug).eq("owner_id", user.id).maybeSingle();
      if (own) {
        const { data: full } = await supabase
          .from("businesses").select("id,name,slug,owner_id,moderation_status,publication_status").eq("id", own.id).single();
        return (
          <div className="mx-auto max-w-3xl px-4 py-10">
            <Card className="p-8 text-center">
              <Badge tone="accent" className="mb-3">Pending review</Badge>
              <h1 className="text-xl font-extrabold text-navy-900">{full?.name ?? "Your business"}</h1>
              <p className="mt-2 text-sm text-navy-600">
                Your business is waiting for admin approval. You'll be notified once it's published.
              </p>
              <ButtonLink href="/dashboard/businesses" className="mt-4">Back to my businesses</ButtonLink>
            </Card>
          </div>
        );
      }
    }
    notFound();
  }

  if (b.publication_status !== "published" || b.moderation_status !== "approved") {
    if (!pendingMode) notFound();
  }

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

  // Record view (privacy-preserving; no IP persisted)
  await recordEvent({
    businessId: b.id,
    eventType: "view",
    request: { ip: null, userAgent: null },
    referrer: null,
  });

  const jsonLd = localBusinessJsonLd({
    name: b.name, slug: b.slug, description: b.description, tagline: b.tagline,
    phone: b.primary_phone, website: b.website, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    addressLine1: loc.address_line1, city: loc.city, state: loc.state_region,
    postalCode: loc.postal_code, country: loc.country_code,
    latitude: loc.latitude, longitude: loc.longitude,
    hours: hours.map((h: any) => ({
      weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed,
    })),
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
              <Link href={`/categories#${(b.category as any).slug}`} className="hover:text-brand-700">
                {(b.category as any).name}
              </Link>
            </>
          )}
          <span className="mx-1">/</span>
          <span className="text-navy-900">{b.name}</span>
        </div>
      </div>

      {pendingMode && (
        <div className="border-b border-accent-400/40 bg-accent-400/15 px-4 py-2 text-center text-sm text-navy-700">
          Preview mode Ã¢â‚¬â€ this business is pending admin review.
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
                  {b.verification_status === "verified" && (
                    <Badge tone="brand"><BadgeCheck className="size-3" /> Verified</Badge>
                  )}
                </div>
                {b.tagline && <p className="mt-1 text-sm text-navy-600 md:text-base">{b.tagline}</p>}
                <div className="mt-2 flex flex-wrap items-center gap-3 text-sm text-navy-600">
                  {(b.category as any) && (
                    <span className="rounded-full bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">
                      {(b.category as any).name}
                    </span>
                  )}
                  {reviewRows.length > 0 && <Stars rating={avgRating} reviewsLabel={String(reviewRows.length)} />}
                  {loc && (
                    <span className="flex items-center gap-1">
                      <MapPin className="size-4 text-primary-600" aria-hidden />
                      {[loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}
                    </span>
                  )}
                </div>
              </div>
            </div>

            <div className="mt-5">
              <ProfileActions
                businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website}
                saved={isSaved} following={isFollowing}
                lat={loc?.latitude ?? null} lng={loc?.longitude ?? null}
              />
            </div>

            {b.description && (
              <section className="mt-6">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2>
                <p className="whitespace-pre-line text-sm leading-6 text-navy-700">{b.description}</p>
              </section>
            )}

            {keywords.length > 0 && (
              <div className="mt-4 flex flex-wrap gap-1.5">
                {keywords.map((k) => (
                  <span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>
                ))}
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
                    {p.image_url && (
                      <div className="relative h-24">
                        <Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
                      </div>
                    )}
                    <div className="p-3">
                      <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
                      {typeof p.price === "number" && p.price > 0 && (
                        <p className="mt-0.5 text-xs font-semibold text-brand-700">
                          {p.currency_code ?? ""} {p.price.toLocaleString()}
                        </p>
                      )}
                      {p.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{p.description}</p>}
                      {p.external_link && (
                        <a href={p.external_link} target="_blank" rel="noopener" className="mt-2 inline-block text-xs font-semibold text-primary-700">
                          Inquire Ã¢â€ â€™
                        </a>
                      )}
                    </div>
                  </Card>
                ))}
              </div>
            </section>
          )}

          {hours.length > 0 && (
            <section>
              <h2 className="mb-3 flex items-center gap-1 text-sm font-extrabold text-navy-900">
                <Clock className="size-4 text-primary-600" /> Hours
              </h2>
              <div className="rounded-lg border border-line p-3 text-sm">
                {["Sun","Mon","Tue","Wed","Thu","Fri","Sat"].map((d, i) => {
                  const h = hours.find((x: any) => x.weekday === i);
                  return (
                    <div key={i} className="flex items-center justify-between border-b border-line py-1 last:border-0">
                      <span className="w-12 text-xs font-semibold text-navy-700">{d}</span>
                      <span className="text-xs text-navy-600">
                        {h?.is_closed || !h?.opens_at ? "Closed" : `${h.opens_at.slice(0,5)} Ã¢â‚¬â€œ ${h.closes_at.slice(0,5)}`}
                      </span>
                    </div>
                  );
                })}
              </div>
            </section>
          )}

          <section>
            <div className="mb-3 flex items-center justify-between">
              <h2 className="flex items-center gap-1 text-sm font-extrabold text-navy-900">
                <MessageSquare className="size-4 text-primary-600" /> Reviews ({reviewRows.length})
              </h2>
              <ButtonLink href={user ? `#write-review` : `/login?next=/biz/${b.slug}`} variant="outlinePrimary" size="sm">
                Write a review
              </ButtonLink>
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
              {b.primary_phone && (
                <a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
                  <Phone className="size-4 text-primary-600" /> {b.primary_phone}
                </a>
              )}
              {b.website && (
                <a href={b.website} target="_blank" rel="noopener" className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
                  <Globe className="size-4 text-primary-600" /> {new URL(b.website).host}
                </a>
              )}
              {loc && (
                <p className="flex items-start gap-2 text-navy-700">
                  <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
                  {[loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}
                </p>
              )}
            </div>
            {social.length > 0 && (
              <div className="mt-3 flex flex-wrap gap-2 border-t border-line pt-3">
                {social.map((s: any, i: number) => (
                  <a key={i} href={s.url} target="_blank" rel="noopener" className="rounded-lg bg-soft px-2 py-1 text-xs font-semibold capitalize text-navy-700 hover:bg-primary-50 hover:text-primary-700">
                    {s.platform}
                  </a>
                ))}
              </div>
            )}
          </Card>

          {loc?.latitude && loc?.longitude && (
            <Card className="overflow-hidden">
              <div className="h-56">
                <MapEmbed lat={loc.latitude} lng={loc.longitude} name={b.name} />
              </div>
              <div className="flex gap-2 p-3">
                <a
                  href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`}
                  target="_blank" rel="noopener"
                  className={buttonClasses("primary", "sm", "flex-1")}
                >
                  Get directions
                </a>
                <button onClick={() => navigator.clipboard?.writeText(siteUrl(`/biz/${b.slug}`))} className={buttonClasses("outline", "sm")}>
                  <Share2 className="size-4" /> Share
                </button>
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

function buttonClasses(variant: "primary" | "outline", size: "sm", className?: string) {
  const { buttonClasses } = require("@/components/ui");
  return buttonClasses(variant, size, className);
}
