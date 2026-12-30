import { ProfileMap } from "@/components/map/profile-map";
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { MessageSquare } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { recordEvent } from "@/lib/analytics";
import { businessMetadata } from "@/lib/seo";
import { getMySavedBusinessIds, getMyFollowedBusinessIds } from "@/lib/customer/actions";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { richBusinessJsonLd, breadcrumbJsonLd } from "@/lib/seo-rich";
import { ProfileActions } from "./actions";
import { ShareButton } from "./share-button";
import { MarkSeen } from "@/components/mark-seen";
import { ReviewForm } from "./review-form";
import { MapsStyleHeader, MapsStylePhotos, MapsStyleInfoHours } from "./profile-maps-shell";
import { hoursAre247 } from "@/lib/hours";
import { ProfileTabs, type ProfileTab } from "@/components/profile/profile-tabs";
import { AtAGlance } from "@/components/profile/at-a-glance";
import { RatingSummary } from "@/components/profile/rating-summary";
import { ClaimCta } from "@/components/profile/claim-cta";
import { ContactCard } from "@/components/profile/contact-card";
import { SimilarBusinesses } from "@/components/profile/similar-businesses";
import { ProductCard } from "@/components/profile/product-card";
import { ClickTracker } from "@/components/profile/click-tracker";
import { EventsBlock } from "@/components/profile/events-block";
import { LocationsBlock } from "@/components/profile/locations-block";
import { SubcategoryChips, getSubcategoryNames } from "@/components/profile/subcategory-chips";
import { createAdminClient } from "@/lib/supabase/admin";
import { headers } from "next/headers";

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses")
    .select("id,name,slug,tagline,description,meta_description,logo_url,cover_image_url,verification_status,business_categories(name),keywords:business_keywords(keyword),locations:business_locations(city,state_region,is_primary)")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved").maybeSingle();
  if (!b) return { title: "Business not found", robots: { index: false, follow: false } };
  const cat = (b.business_categories as { name?: string } | null)?.name ?? null;
  const locs = ((b.locations as { city?: string | null; state_region?: string | null; is_primary?: boolean }[] | null) ?? []);
  const prim = locs.find((l) => l.is_primary) ?? locs[0] ?? null;
  const kws = ((b.keywords as { keyword: string }[] | null) ?? []).map((k) => k.keyword);
  const subs = await getSubcategoryNames(b.id);
  return businessMetadata({
    name: b.name, slug: b.slug, tagline: b.tagline, description: b.description,
    metaDescription: b.meta_description, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    categoryName: cat, verified: b.verification_status === "verified", city: prim?.city ?? null, keywords: [...kws, ...subs],
  });
}

const BUSINESS_SELECT = `
  id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status, services, industries, google_rating, google_review_count, google_maps_url, research_sources, research_notes, image_source_url, last_researched_at, gallery_urls,
  verification_status, moderation_status, publication_status, meta_description,
  category:business_categories(id, name, slug),
  locations:business_locations(
    id, name, address_line1, address_line2, district, city, state_region, country_code, postal_code, latitude, longitude, is_primary,
    country:countries(name)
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
  const subcatNames = await getSubcategoryNames(b.id);
  const { data: descExtras } = await supabase.from("businesses").select("about, long_description, summary, business_description").eq("id", b.id).maybeSingle();
  const profileDescription: string | null = (b.description as string | null) || (b.tagline as string | null) || (b.meta_description as string | null) || ((descExtras as any)?.about ?? null) || ((descExtras as any)?.long_description ?? null) || ((descExtras as any)?.summary ?? null) || ((descExtras as any)?.business_description ?? null);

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
  try {
    const h = await headers();
    const admin = createAdminClient();
    let refDomain: string | null = null;
    try { const r = h.get("referer"); refDomain = r ? new URL(r).hostname : null; } catch {}
    await admin.from("profile_events").insert({ business_id: b.id, event_type: "view", country: h.get("x-vercel-ip-country"), region: h.get("x-vercel-ip-country-region"), city: h.get("x-vercel-ip-city"), referrer: refDomain });
  } catch {}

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
    keywords: [...keywords, ...subcatNames], sameAs: social.map((s: any) => s.url),
    rating: avgRating, reviewCount: totalRatings,
    reviews: reviewRows.slice(0, 5).map((r) => ({ author: r.author?.[0]?.full_name ?? "Reviewer", rating: r.rating, title: r.title, body: r.body, date: r.created_at })),
    hours: hours.map((h: any) => ({ weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed })),
  });
  const breadcrumbLd = breadcrumbJsonLd([
    { name: "Home", path: "/" },
    { name: "Categories", path: "/categories" },
    ...((b.category as any) ? [{ name: (b.category as any).name, path: `/categories/${(b.category as any).slug}` }] : []),
    { name: b.name, path: `/${b.slug}` },
  ]);

  const addressText = loc
  ? [
      loc.address_line1,
      loc.address_line2,
      loc.district,
      loc.city,
      [loc.state_region, loc.postal_code].filter(Boolean).join(" "),
      loc.country?.name ?? loc.country_code,
    ].filter(Boolean).join(", ")
  : null;
  const publicPhones: string[] = Array.isArray(b.public_phones) ? b.public_phones : [];
  const publicEmails: string[] = Array.isArray(b.public_emails) ? b.public_emails : [];
  const hasProducts = (products ?? []).length > 0;
  const hasServices = (Array.isArray(b.services) && b.services.length > 0) || (Array.isArray(b.industries) && b.industries.length > 0);
  const tabs: ProfileTab[] = [
    { id: "overview", label: "Overview" },
    ...(profileDescription ? [{ id: "about", label: "About" }] : []),
    ...(hasServices ? [{ id: "services", label: "Services" }] : []),
    ...(hasProducts ? [{ id: "products", label: "Products" }] : []),
    ...(galleryImages.length ? [{ id: "photos", label: "Photos" }] : []),
    { id: "reviews", label: "Reviews" },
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
      
      <MarkSeen slug={b.slug} />
      <ClickTracker businessId={b.id} />

      <div className="border-b border-line bg-soft">
        <div className="mx-auto max-w-7xl px-4 py-3 text-xs text-navy-600 lg:px-6">
          <Link href="/" className="hover:text-brand-700">Home</Link>
          <span className="mx-1">/</span>
          <Link href="/categories" className="hover:text-brand-700">Categories</Link>
          {(b.category as any) && (
            <>
              <span className="mx-1">/</span>
              <Link href={`/categories/${(b.category as any).slug}`} className="hover:text-brand-700">{(b.category as any).name}</Link>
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
        <div className="space-y-6 pb-24 lg:pb-0">
          <div id="overview" className="scroll-mt-28 -mx-4 overflow-hidden bg-white sm:mx-0 sm:rounded-2xl sm:border sm:border-line">
            <MapsStyleHeader
              name={b.name} logoUrl={b.logo_url} coverUrl={b.cover_image_url}
              verified={b.verification_status === "verified" && hasVerifiedBadge === true}
              categoryName={(b.category as any)?.name ?? null}
              city={loc?.city ?? null} stateRegion={loc?.state_region ?? null}
              rating={avgRating} reviewCount={totalRatings}
              googleRating={b.google_rating ? Number(b.google_rating) : null}
              googleReviewCount={b.google_review_count ? Number(b.google_review_count) : null}
              is247={is247} claimed={claimed} summary={profileDescription ? (() => { const t = String(profileDescription).split(". ")[0]; if (t.length <= 180) return t; const c = t.slice(0, 180); const a = c.lastIndexOf(" "); return (a > 100 ? c.slice(0, a) : c) + "..."; })() : null}
            />
            <div className="px-4 pt-4 pb-2">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website} saved={isSaved} following={isFollowing} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            {whatsapp && (<a href={`https://wa.me/${whatsapp.replace(/\D/g, "")}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "mt-2")}>WhatsApp</a>)}
            </div>
            {keywords.length > 0 && (
              <div className="flex flex-wrap gap-1.5 px-4 pb-4 pt-2">
                {keywords.map((k) => (<span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>))}
              </div>
            )}
          </div>



          <ProfileTabs tabs={tabs} />

          <SubcategoryChips businessId={b.id} />
          <AtAGlance foundedYear={foundedYear} highlights={highlights} />

          {(b.description || b.tagline) && (
            <section id="about" className="scroll-mt-28">
              <h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2>
              <p className="whitespace-pre-line text-sm leading-6 text-navy-700">{profileDescription}</p>
            </section>
          )}

          <section className="rounded-xl border border-line bg-white p-4 lg:hidden">
            <h2 className="mb-3 text-sm font-extrabold text-navy-900">Contact</h2>
            <ContactCard {...contactProps} />
            {!claimed && <div className="mt-3 border-t border-line pt-3"><ClaimCta slug={b.slug} claimStatus={b.claim_status ?? null} /></div>}
          </section>

          <div className="rounded-xl border border-line bg-white p-4 lg:hidden">
            <MapsStyleInfoHours verified={b.verification_status === "verified" && hasVerifiedBadge === true} claimStatus={b.claim_status ?? null} hours={hours} />
            {loc && (
              <div className="mt-4 overflow-hidden rounded-xl border border-line">
                <ProfileMap lat={loc.latitude ?? null} lng={loc.longitude ?? null} name={b.name} address={addressText} className="h-48" />
                {loc.latitude != null && loc.longitude != null && (<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "m-3")}>Get directions</a>)}
              </div>
            )}
          </div>

          

          {hasServices && (
            <section id="services" className="scroll-mt-28 space-y-4">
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

          

          {hasProducts && (
            <section id="products" className="scroll-mt-28">
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Products &amp; Deals</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                {(products ?? []).map((p: any) => (<ProductCard key={p.id} p={p} whatsapp={whatsapp} />))}

              </div>
            </section>
          )}

          {galleryImages.length > 0 && (
            <section id="photos" className="scroll-mt-28 -mx-4 sm:mx-0">
              <MapsStylePhotos images={galleryImages} />
            </section>
          )}

          

          <section id="reviews" className="scroll-mt-28">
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

          <EventsBlock businessId={b.id} />
          <LocationsBlock businessId={b.id} primaryId={loc?.id ?? null} />
          <SimilarBusinesses businessId={b.id} categorySlug={(b.category as any)?.slug ?? null} categoryName={(b.category as any)?.name ?? null} />
        </div>

        <aside className="hidden space-y-4 lg:block" aria-label="Business sidebar">
          <Card className="p-4"><Link href="/map" className={buttonClasses("outline", "sm", "w-full")}>Explore businesses on the map</Link></Card>
          <Card className="p-5">
            <p className="mb-3 text-sm font-extrabold text-navy-900">Contact</p>
            <ContactCard {...contactProps} />
            {!claimed && <div className="mt-3 border-t border-line pt-3"><ClaimCta slug={b.slug} claimStatus={b.claim_status ?? null} /></div>}
          </Card>

          <Card className="p-5">
            <MapsStyleInfoHours verified={b.verification_status === "verified" && hasVerifiedBadge === true} claimStatus={b.claim_status ?? null} hours={hours} />
          </Card>

          {loc && (
            <Card className="overflow-hidden">
              <ProfileMap lat={loc.latitude ?? null} lng={loc.longitude ?? null} name={b.name} address={addressText} className="h-56" />
              <div className="flex gap-2 p-3">
                {loc.latitude != null && loc.longitude != null && (<a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener noreferrer" className={buttonClasses("primary", "sm", "flex-1")}>Get directions</a>)}
                <ShareButton slug={b.slug} />
              </div>
            </Card>
          )}
        </aside>
      </div>

    </>
  );
}

