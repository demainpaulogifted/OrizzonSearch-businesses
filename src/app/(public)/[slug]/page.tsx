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
import { richBusinessJsonLd, breadcrumbJsonLd } from "@/lib/seo-rich";
import { ProfileActions } from "./actions";
import { ShareButton } from "./share-button";
import { MarkSeen } from "@/components/mark-seen";
import { ReviewForm } from "./review-form";
import { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours } from "./profile-maps-shell";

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
      id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status, services, industries, google_rating, google_review_count, google_maps_url, research_sources, research_notes, image_source_url, last_researched_at, gallery_urls, gallery_urls,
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
      const { data: full } = await supabase
        .from("businesses")
        .select(`
          id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status, services, industries, google_rating, google_review_count, google_maps_url, research_sources, research_notes, image_source_url, last_researched_at, gallery_urls, gallery_urls,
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
  const { data: hasVerifiedBadge } = loc?.id
    ? await (supabase as any).rpc("location_has_entitlement", {
        loc_id: loc.id,
        entitlement_key: "verified_badge",
      })
    : { data: false };
  const keywords = (b.keywords as any[]).map((k: any) => k.keyword);
  const hours = b.hours as any[];
  const social = b.social as any[];

  const { data: products } = await supabase
    .from("products").select("*").eq("business_id", b.id).eq("is_active", true).order("sort_order");
  const { data: media } = await supabase
    .from("business_media").select("*").eq("business_id", b.id).order("sort_order");
  const { data: reviews } = await supabase
    .from("reviews").select("id,rating,title,body,created_at,author:profiles(full_name)").eq("business_id", b.id).eq("moderation_status", "approved").order("created_at", { ascending: false }).limit(20);
  const { count: reviewCount } = await supabase
    .from("reviews").select("*", { count: "exact", head: true }).eq("business_id", b.id).eq("moderation_status", "approved");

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

  const galleryImages = [ ...(media ?? []).map((m: any) => ({ src: m.public_url, alt: m.title ?? b.name, caption: m.caption })), ...(((b.gallery_urls ?? []) as string[]).map((u: string) => ({ src: u, alt: b.name, caption: null as string | null }))) ];
  const reviewRows = (reviews ?? []) as { id: string; rating: number; title: string | null; body: string; created_at: string; author: { full_name: string | null }[] | null }[];
  const avgRating = reviewRows.length ? Math.round((reviewRows.reduce((a, r) => a + r.rating, 0) / reviewRows.length) * 10) / 10 : 0;
  const richLd = richBusinessJsonLd({
    name: b.name, slug: b.slug, description: b.description, tagline: b.tagline,
    phone: b.primary_phone, website: b.website, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    addressLine1: loc.address_line1, city: loc.city, state: loc.state_region,
    postalCode: loc.postal_code, country: loc.country_code,
    latitude: loc.latitude, longitude: loc.longitude,
    categoryName: (b.category as any)?.name ?? null,
    keywords, sameAs: social.map((s: any) => s.url),
    rating: avgRating, reviewCount: reviewCount ?? reviewRows.length,
    reviews: reviewRows.slice(0, 5).map((r) => ({ author: r.author?.[0]?.full_name ?? "Reviewer", rating: r.rating, title: r.title, body: r.body, date: r.created_at })),
    hours: hours.map((h: any) => ({ weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed })),
  });
  const breadcrumbLd = breadcrumbJsonLd([
    { name: "Home", path: "/" },
    { name: "Categories", path: "/categories" },
    ...((b.category as any) ? [{ name: (b.category as any).name, path: `/categories#${(b.category as any).slug}` }] : []),
    { name: b.name, path: `/${b.slug}` },
  ]);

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

      <div className="mx-auto max-w-7xl px-4 py-6 lg:grid lg:grid-cols-[minmax(0,1fr)_320px] lg:gap-8 lg:px-6">
        <div className="space-y-6">
          <div className="relative h-40 overflow-hidden rounded-xl bg-navy-900 md:h-60">
            {b.cover_image_url ? (
              <Image src={b.cover_image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 70vw" />
            ) : (
              <div className="absolute inset-0 bg-gradient-to-br from-brand-600 via-primary-600 to-navy-900" aria-hidden />
            )}
            {b.logo_url && (
              <div className="absolute bottom-4 left-4 size-24 overflow-hidden rounded-full border-4 border-white bg-white shadow-lg md:size-28">
                <img src={b.logo_url} alt={`${b.name} logo`} className="size-full object-contain p-1.5" />
              </div>
            )}
          </div>

          <div className={b.logo_url ? "pt-4" : ""}>
            <div className="flex items-start justify-between gap-3">
              <div>
                <div className="flex items-center gap-2">
                  <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{b.name}</h1>
                  {b.verification_status === "verified" && hasVerifiedBadge === true && (<Badge tone="brand"><BadgeCheck className="size-3" /> Verified</Badge>)}
                </div>
                {b.tagline && <p className="mt-1 text-sm text-navy-600 md:text-base">{b.tagline}</p>}
                <div className="mt-2 flex flex-wrap items-center gap-3 text-sm text-navy-600">
                  {(b.category as any) && (<span className="rounded-full bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">{(b.category as any).name}</span>)}
                  {reviewRows.length > 0 && <Stars rating={avgRating} reviewsLabel={String(reviewCount ?? reviewRows.length)} />}
                  {b.google_rating && (<span className="flex items-center gap-1 rounded-full bg-amber-50 px-2.5 py-1 text-xs font-semibold text-amber-700"><Star className="size-3.5" /> {Number(b.google_rating).toFixed(1)}{b.google_review_count ? ` (${b.google_review_count} Google reviews)` : ""}{b.google_maps_url && (<a href={b.google_maps_url} target="_blank" rel="noopener noreferrer" className="underline">Google</a>)}</span>)}
                  {loc && (<span className="flex items-center gap-1"><MapPin className="size-4 text-primary-600" aria-hidden />{[loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</span>)}
                </div>
              </div>
            </div>

            <div className="mt-5">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>

            {keywords.length > 0 && (
              <div className="mt-4 flex flex-wrap gap-1.5">
                {keywords.map((k) => (<span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>))}
              </div>
            )}
          </div>

          <section className="lg:hidden rounded-xl border border-line bg-white p-4">
            <h2 className="mb-3 text-sm font-extrabold text-navy-900">Contact</h2>
            <div className="space-y-2 text-sm">
              {b.primary_phone && (<a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>)}
              {Array.isArray(b.public_phones) && b.public_phones.filter((phone: string) => phone && phone !== b.primary_phone).map((phone: string) => (<a key={phone} href={`tel:${phone}`} className="flex items-center gap-2 text-navy-700"><Phone className="size-4 text-primary-600" /> {phone}</a>))}
              {Array.isArray(b.public_emails) && b.public_emails.map((email: string) => (<a key={email} href={`mailto:${email}`} className="flex items-center gap-2 break-all text-navy-700"><span className="text-primary-600">✉</span> {email}</a>))}
              {b.website && (<a href={b.website} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700"><Globe className="size-4 text-primary-600" /> {new URL(b.website).host}</a>)}
            </div>
            {b.directory_source && (<p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">Directory source: {b.directory_source}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation. {b.directory_source_url && <a href={b.directory_source_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>}</p>)}
          </section>
          {galleryImages.length > 0 && (
            <section>
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Photos</h2>
              <BusinessGallery images={galleryImages} />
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

            {b.description && (
              <section className="mt-6">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2>
                <p className="whitespace-pre-line text-sm leading-6 text-navy-700">{b.description}</p>
              </section>
            )}

                      {Array.isArray(b.services) && b.services.length > 0 && (
              <section className="mt-6">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">Services &amp; Specialisations</h2>
                <ul className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                  {b.services.map((s: string) => (<li key={s} className="flex items-start gap-2 text-sm text-navy-700"><span className="mt-1 size-1.5 shrink-0 rounded-full bg-primary-600" />{s}</li>))}
                </ul>
              </section>
            )}

            {Array.isArray(b.industries) && b.industries.length > 0 && (
              <section className="mt-6">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">Industries Served</h2>
                <div className="flex flex-wrap gap-1.5">{b.industries.map((i: string) => (<span key={i} className="rounded-full bg-soft px-2.5 py-1 text-xs font-semibold text-navy-700">{i}</span>))}</div>
              </section>
            )}

            {Array.isArray(b.research_sources) && b.research_sources.length > 0 && (
              <section className="mt-6 rounded-xl border border-line bg-white p-4">
                <h2 className="mb-2 text-sm font-extrabold text-navy-900">Verified Sources</h2>
                <ul className="space-y-1 text-sm">
                  {b.research_sources.map((s: any, i: number) => (<li key={i}><a href={s.url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline break-all">{s.label || s.url}</a></li>))}
                </ul>
                {b.last_researched_at && (<p className="mt-2 text-xs text-navy-500">Last researched: {new Date(b.last_researched_at).toLocaleDateString()}</p>)}
                {b.research_notes && (<p className="mt-2 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">{b.research_notes}</p>)}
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

          <section id="reviews">
            <div className="mb-3 flex items-center justify-between">
              <h2 className="flex items-center gap-1 text-sm font-extrabold text-navy-900"><MessageSquare className="size-4 text-primary-600" /> Reviews ({reviewCount ?? reviewRows.length})</h2>
              <ButtonLink href={user ? `#write-review` : `/login?next=/${b.slug}`} variant="outlinePrimary" size="sm">Write a review</ButtonLink>
            </div>
            {user ? <div className="mb-4"><ReviewForm businessId={b.id} /></div> : <p className="mb-4 rounded-lg bg-soft p-3 text-xs text-navy-600">Please <a href={`/login?next=/${b.slug}`} className="font-semibold text-primary-700">sign in</a> to write a review.</p>}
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
              {Array.isArray(b.public_phones) && b.public_phones.filter((phone: string) => phone && phone !== b.primary_phone).map((phone: string) => (<a key={phone} href={`tel:${phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {phone}</a>))}
              {Array.isArray(b.public_emails) && b.public_emails.map((email: string) => (<a key={email} href={`mailto:${email}`} className="flex items-center gap-2 break-all text-navy-700 hover:text-brand-700"><span className="text-primary-600">✉</span> {email}</a>))}
              {b.website && (<a href={b.website} target="_blank" rel="noopener" className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Globe className="size-4 text-primary-600" /> {new URL(b.website).host}</a>)}
              {loc && (<p className="flex items-start gap-2 text-navy-700"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />{[loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</p>)}
            </div>
          {b.directory_source && (
            <p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">
              Directory source: {b.directory_source}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation with the business.
              {b.directory_source_url && <> <a href={b.directory_source_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>.</>}
            </p>
          )}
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
