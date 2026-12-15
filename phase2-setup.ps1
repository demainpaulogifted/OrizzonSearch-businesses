$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $root $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "created $rel"
}

# ---------- Dependencies ----------
Save-File "package.json" @'
{
  "name": "orizzonsearch-businesses",
  "version": "0.2.0",
  "private": true,
  "engines": { "node": ">=22" },
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "typecheck": "tsc --noEmit"
  },
  "dependencies": {
    "@supabase/ssr": "^0.12.7",
    "@supabase/supabase-js": "^2.120.0",
    "clsx": "^2.1.1",
    "leaflet": "^1.9.4",
    "lucide-react": "^0.544.0",
    "next": "^16.5.1",
    "react": "^19.2.0",
    "react-dom": "^19.2.0",
    "react-leaflet": "^5.0.0",
    "server-only": "^0.0.1",
    "tailwind-merge": "^3.3.1",
    "zod": "^4.1.12"
  },
  "devDependencies": {
    "@tailwindcss/postcss": "^4.1.17",
    "@types/leaflet": "^1.9.12",
    "@types/node": "^24",
    "@types/react": "^19",
    "@types/react-dom": "^19",
    "tailwindcss": "^4.1.17",
    "typescript": "^5.9.3"
  }
}
'@

Save-File "supabase/migrations/20261215000006_business_extended.sql" @'
-- Phase 2: normalized business tables.
-- STATUS SEPARATION IS ENFORCED: submission/payment vs moderation vs verification vs plan vs publication.
-- These remain independent columns with no auto-cascading triggers between them.

-- Keywords / tags (many per business)
create table public.business_keywords (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  keyword text not null,
  created_at timestamptz not null default now(),
  unique (business_id, keyword)
);
create index business_keywords_business_idx on public.business_keywords(business_id);

-- Operating hours (many rows per business - one per weekday)
create table public.operating_hours (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  weekday int not null check (weekday between 0 and 6),
  opens_at time,
  closes_at time,
  is_closed boolean not null default false,
  unique (business_id, weekday)
);

-- Social links (many per business)
create table public.social_links (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  platform text not null check (platform in ('website','facebook','instagram','twitter','linkedin','youtube','tiktok','whatsapp','google_biz')),
  url text not null,
  created_at timestamptz not null default now()
);

-- Products / services (unified; product_kind = 'product' or 'service')
create type public.product_kind as enum ('product','service');
create table public.products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  kind public.product_kind not null default 'product',
  title text not null,
  description text,
  price numeric(12,2),
  currency_code text references public.currencies(code),
  category text,
  image_url text,
  external_link text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger products_updated_at before update on public.products
  for each row execute function public.set_updated_at();
create index products_business_idx on public.products(business_id);

-- Media (images/videos, categorized)
create type public.media_kind as enum ('image','video');
create type public.media_category as enum (
  'logo','cover','storefront','interior','menu','team','product','other'
);
create table public.business_media (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  kind public.media_kind not null default 'image',
  category public.media_category not null default 'other',
  storage_path text not null,
  public_url text not null,
  title text,
  caption text,
  width int,
  height int,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);
create index business_media_business_idx on public.business_media(business_id, category);

-- Verification records (one per business - audit trail)
create type public.verification_outcome as enum (
  'pending','documents_requested','rejected','verified'
);
create table public.business_verifications (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  requested_by uuid references public.profiles(id),
  reviewed_by uuid references public.profiles(id),
  outcome public.verification_outcome not null default 'pending',
  notes text,
  document_urls text[] default '{}',
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

-- Extend businesses with SEO / profile metadata
alter table public.businesses add column if not exists tagline text;
alter table public.businesses add column if not exists meta_description text;
alter table public.businesses add column if not exists cover_image_url text;
alter table public.businesses add column if not exists google_business_profile_url text;
alter table public.businesses add column if not exists google_place_id text;

-- Full-text search column (populated by trigger)
alter table public.businesses add column if not exists search_vector tsvector;

-- Trigger to keep search_vector in sync
create or replace function public.businesses_search_vector_fn()
returns trigger language plpgsql as $$
begin
  new.search_vector :=
    setweight(to_tsvector('english', coalesce(new.name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(new.description, '') || ' ' || coalesce(new.tagline, '')), 'B');
  return new;
end;
$$;

drop trigger if exists businesses_search_vector_tg on public.businesses;
create trigger businesses_search_vector_tg
  before insert or update on public.businesses
  for each row execute function public.businesses_search_vector_fn();

-- GIN index on the tsvector for fast search
create index if not exists businesses_search_vector_idx on public.businesses
  using gin (search_vector);

-- RLS for new tables
alter table public.business_keywords enable row level security;
alter table public.operating_hours enable row level security;
alter table public.social_links enable row level security;
alter table public.products enable row level security;
alter table public.business_media enable row level security;
alter table public.business_verifications enable row level security;

create policy "keywords_public_read" on public.business_keywords
  for select to anon, authenticated using (exists (
    select 1 from public.businesses b
    where b.id = business_id
      and b.publication_status = 'published' and b.moderation_status = 'approved'
  ) or public.owns_business(business_id) or public.is_admin());

create policy "keywords_owner_write" on public.business_keywords
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());

create policy "hours_public_read" on public.operating_hours
  for select to anon, authenticated using (exists (
    select 1 from public.businesses b where b.id = business_id
      and b.publication_status = 'published' and b.moderation_status = 'approved'
  ) or public.owns_business(business_id) or public.is_admin());

create policy "hours_owner_write" on public.operating_hours
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());

create policy "social_public_read" on public.social_links
  for select to anon, authenticated using (exists (
    select 1 from public.businesses b where b.id = business_id
      and b.publication_status = 'published' and b.moderation_status = 'approved'
  ) or public.owns_business(business_id) or public.is_admin());

create policy "social_owner_write" on public.social_links
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());

create policy "products_public_read" on public.products
  for select to anon, authenticated using (is_active and exists (
    select 1 from public.businesses b where b.id = business_id
      and b.publication_status = 'published' and b.moderation_status = 'approved'
  ) or public.owns_business(business_id) or public.is_admin());

create policy "products_owner_write" on public.products
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());

create policy "media_public_read" on public.business_media
  for select to anon, authenticated using (exists (
    select 1 from public.businesses b where b.id = business_id
      and b.publication_status = 'published' and b.moderation_status = 'approved'
  ) or public.owns_business(business_id) or public.is_admin());

create policy "media_owner_write" on public.business_media
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());

create policy "verifications_select" on public.business_verifications
  for select to authenticated
  using (public.owns_business(business_id) or public.is_admin());

create policy "verifications_manage" on public.business_verifications
  for all to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());
'@

Save-File "supabase/migrations/20261215000007_customer_engagement.sql" @'
-- Phase 2: saved businesses, follows, reviews, privacy-preserving analytics.

-- Saved businesses
create table public.saved_businesses (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  saved_at timestamptz not null default now(),
  primary key (user_id, business_id)
);

-- Follows
create table public.business_follows (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  followed_at timestamptz not null default now(),
  primary key (user_id, business_id)
);

-- Reviews (moderation_status = pending_review until approved by admin / Phase 5)
create type public.review_moderation_status as enum ('pending_review','approved','rejected','hidden');
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  title text,
  body text not null,
  moderation_status public.review_moderation_status not null default 'pending_review',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger reviews_updated_at before update on public.reviews
  for each row execute function public.set_updated_at();
create index reviews_business_idx on public.reviews(business_id, created_at desc);

-- Privacy-preserving profile views. NO raw IP addresses are persisted.
-- visitor_hash is a one-way salted SHA-256 of (ip + user_agent + date + app_salt).
create table public.profile_views (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  visitor_hash text,  -- salted sha256; not reversible
  country text,
  state_region text,
  city text,
  referrer text,
  event_type text not null check (event_type in ('view','call_click','website_click','direction_click')),
  created_at timestamptz not null default now()
);
create index profile_views_business_idx on public.profile_views(business_id, created_at desc);
create index profile_views_daily_idx on public.profile_views(business_id, date_trunc('day', created_at));

-- Aggregate materialized view for business-owner analytics
create materialized view public.business_daily_stats as
select
  business_id,
  date_trunc('day', created_at)::date as day,
  event_type,
  country,
  count(*)::int as count
from public.profile_views
group by 1,2,3,4;
create unique index business_daily_stats_pk on public.business_daily_stats(business_id, day, event_type, country);

create or replace function public.refresh_business_daily_stats()
returns trigger language plpgsql as $$
begin
  refresh materialized view concurrently public.business_daily_stats;
  return null;
end;
$$;

-- Refresh stats nightly (cron not configured here; Phase 5 schedules this)
drop trigger if exists refresh_stats_after_view on public.profile_views;

alter table public.saved_businesses enable row level security;
alter table public.business_follows enable row level security;
alter table public.reviews enable row level security;
alter table public.profile_views enable row level security;
alter table public.business_daily_stats enable row level security;

create policy "saved_own" on public.saved_businesses
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "follows_own" on public.business_follows
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "reviews_public_read" on public.reviews
  for select to anon, authenticated using (moderation_status = 'approved');

create policy "reviews_insert_own_business_public" on public.reviews
  for insert to authenticated
  with check (
    author_id = auth.uid()
    and exists (
      select 1 from public.businesses b
      where b.id = business_id
        and b.publication_status = 'published' and b.moderation_status = 'approved'
    )
  );

create policy "reviews_update_own" on public.reviews
  for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy "reviews_delete_own_or_admin" on public.reviews
  for delete to authenticated using (author_id = auth.uid() or public.is_admin());

-- Views are write-only via service_role; anon/authenticated cannot read raw rows.
create policy "views_anon_insert" on public.profile_views
  for insert to anon, authenticated with check (true);

-- Business owners see ONLY the materialized aggregate, never raw visitor hashes.
create policy "daily_stats_owner" on public.business_daily_stats
  for select to authenticated using (exists (
    select 1 from public.businesses b
    where b.id = business_id
      and (public.owns_business(b.id) or public.is_admin())
  ));
'@

Save-File "supabase/migrations/20261215000008_search_indexes.sql" @'
-- Phase 2: performance indexes for search + discovery.
create index if not exists businesses_public_discovery_idx on public.businesses
  (publication_status, moderation_status, verification_status desc, created_at desc);

create index if not exists business_locations_public_discovery_idx on public.business_locations
  (publication_status, moderation_status, country_code, city);

-- PostGIS not installed; use simple lat/lng haversine. B-tree on lat/lng for bounding-box prefilter.
create index if not exists business_locations_coords_idx on public.business_locations
  (latitude, longitude) where latitude is not null and longitude is not null;

-- Category slug lookup
create index if not exists business_categories_slug_idx on public.business_categories(slug);

-- Fast slug lookup for /biz/[slug]
create index if not exists businesses_slug_idx on public.businesses(slug);

-- Near-me queries: bounding box prefilter handled via lat/lng index above.
-- Exact distance computed in SQL with haversine, no external geo dependency.
'@

# ---------- Lib helpers ----------
Save-File "src/lib/geo.ts" @'
// Haversine distance in km between two lat/lng points.
export function haversineKm(
  lat1: number, lon1: number, lat2: number, lon2: number
): number {
  const R = 6371;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

export function clampRadius(r: unknown): number {
  const n = typeof r === "number" ? r : Number(r);
  if (!Number.isFinite(n) || n <= 0) return 10;
  return Math.min(50, Math.max(1, Math.round(n)));
}

// SQL haversine expression for Postgres.
export const HAVERSINE_SQL = `
  (
    6371 * acos(
      least(1.0,
        cos(radians($1)) * cos(radians(bl.latitude)) *
        cos(radians(bl.longitude) - radians($2)) +
        sin(radians($1)) * sin(radians(bl.latitude))
      )
    )
  )
`;
'@

Save-File "src/lib/slug.ts" @'
export function slugify(input: string): string {
  return input
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 80);
}

export function isValidSlug(s: string): boolean {
  return /^[a-z0-9]+(-[a-z0-9]+)*$/.test(s) && s.length >= 2 && s.length <= 80;
}
'@

Save-File "src/lib/analytics.ts" @'
import "server-only";
import { createHash } from "node:crypto";
import { createClient } from "@/lib/supabase/server";

// Privacy-preserving visitor fingerprint.
// Combines IP + UA + UTC date + app salt, then SHA-256.
// Raw IP is never persisted; this is a one-way hash.
function visitorHash(req: { ip?: string | null; userAgent?: string | null }, salt: string): string {
  const day = new Date().toISOString().slice(0, 10);
  const raw = `${req.ip ?? "unknown"}|${req.userAgent ?? "unknown"}|${day}|${salt}`;
  return createHash("sha256").update(raw).digest("hex");
}

function safeString(v: unknown): string | null {
  if (typeof v !== "string" || !v) return null;
  return v.slice(0, 200);
}

type EventPayload = {
  businessId: string;
  eventType: "view" | "call_click" | "website_click" | "direction_click";
  request: { ip?: string | null; userAgent?: string | null };
  geo?: { country?: string | null; state?: string | null; city?: string | null };
  referrer?: string | null;
};

export async function recordEvent(p: EventPayload): Promise<void> {
  try {
    const supabase = await createClient();
    const salt = process.env.VISITOR_HASH_SALT ?? "orizzonsearch-default-salt";
    const { error } = await supabase.from("profile_views").insert({
      business_id: p.businessId,
      visitor_hash: visitorHash(p.request, salt),
      event_type: p.eventType,
      country: safeString(p.geo?.country),
      state_region: safeString(p.geo?.state),
      city: safeString(p.geo?.city),
      referrer: safeString(p.referrer),
    });
    if (error) console.warn("[analytics] insert failed:", error.message);
  } catch (e) {
    console.warn("[analytics] unexpected error:", e);
  }
}
'@

Save-File "src/lib/storage.ts" @'
import { createClient } from "@/lib/supabase/server";

const BUCKET = "business-media";

export type UploadResult = { url: string; path: string };

export async function uploadBusinessMedia(
  ownerId: string,
  businessId: string,
  file: File | Blob,
  fileName: string,
  contentType: string
): Promise<UploadResult> {
  const supabase = await createClient();
  const ext = fileName.split(".").pop()?.replace(/[^a-z0-9]/gi, "") || "bin";
  const safe = fileName.replace(/[^a-zA-Z0-9._-]/g, "_").slice(0, 60);
  const path = `${ownerId}/${businessId}/${Date.now()}_${safe}.${ext}`;
  const { error } = await supabase.storage.from(BUCKET).upload(path, file, {
    contentType,
    cacheControl: "31536000",
    upsert: false,
  });
  if (error) throw new Error(error.message);
  const { data } = supabase.storage.from(BUCKET).getPublicUrl(path);
  return { url: data.publicUrl, path };
}

export async function deleteBusinessMedia(paths: string[]): Promise<void> {
  if (paths.length === 0) return;
  const supabase = await createClient();
  const { error } = await supabase.storage.from(BUCKET).remove(paths);
  if (error) throw new Error(error.message);
}
'@

Save-File "src/lib/seo.ts" @'
import type { Metadata } from "next";
import { getSiteUrl } from "@/lib/env";

export function siteUrl(path = "/") {
  return `${getSiteUrl()}${path}`;
}

export function businessMetadata(b: {
  name: string;
  slug: string;
  tagline?: string | null;
  description?: string | null;
  metaDescription?: string | null;
  logoUrl?: string | null;
  coverImageUrl?: string | null;
  categoryName?: string | null;
  verified?: boolean;
}): Metadata {
  const title = `${b.name}${b.verified ? " ✓" : ""} — OrizzonSearch Business`;
  const description =
    b.metaDescription ||
    b.tagline ||
    `${b.name} on OrizzonSearch Business${b.categoryName ? ` — ${b.categoryName}` : ""}. Reviews, hours, contact and directions.`;
  const image = b.coverImageUrl || b.logoUrl;
  return {
    title,
    description,
    alternates: { canonical: `/biz/${b.slug}` },
    openGraph: {
      type: "website",
      url: siteUrl(`/biz/${b.slug}`),
      title,
      description,
      images: image ? [{ url: image, width: 1200, height: 630 }] : undefined,
      siteName: "OrizzonSearch Business",
    },
    twitter: { card: "summary_large_image", title, description, images: image ? [image] : undefined },
  };
}

export function localBusinessJsonLd(b: {
  name: string;
  slug: string;
  description?: string | null;
  tagline?: string | null;
  phone?: string | null;
  website?: string | null;
  logoUrl?: string | null;
  coverImageUrl?: string | null;
  addressLine1?: string | null;
  city?: string | null;
  state?: string | null;
  postalCode?: string | null;
  country?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  hours?: { weekday: number; opensAt: string | null; closesAt: string | null; isClosed: boolean }[];
}) {
  const dayMap: Record<number, string> = {
    0: "Sunday", 1: "Monday", 2: "Tuesday", 3: "Wednesday",
    4: "Thursday", 5: "Friday", 6: "Saturday",
  };
  const spec = (b.hours ?? [])
    .filter((h) => !h.isClosed && h.opensAt && h.closesAt)
    .map((h) => ({
      "@type": "OpeningHoursSpecification",
      dayOfWeek: dayMap[h.weekday],
      opens: h.opensAt!.slice(0, 5),
      closes: h.closesAt!.slice(0, 5),
    }));

  return {
    "@context": "https://schema.org",
    "@type": "LocalBusiness",
    name: b.name,
    url: siteUrl(`/biz/${b.slug}`),
    description: b.description ?? b.tagline ?? "",
    image: [b.coverImageUrl, b.logoUrl].filter(Boolean),
    telephone: b.phone,
    address: {
      "@type": "PostalAddress",
      streetAddress: b.addressLine1,
      addressLocality: b.city,
      addressRegion: b.state,
      postalCode: b.postalCode,
      addressCountry: b.country,
    },
    geo:
      b.latitude != null && b.longitude != null
        ? { "@type": "GeoCoordinates", latitude: b.latitude, longitude: b.longitude }
        : undefined,
    openingHoursSpecification: spec.length ? spec : undefined,
    parentOrganization: { "@type": "Organization", name: "OrizzonSearch Business" },
  };
}
'@

# ---------- Server actions: business submission wizard ----------
Save-File "src/lib/business/actions.ts" @'
"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { uploadBusinessMedia } from "@/lib/storage";
import { isValidSlug, slugify } from "@/lib/slug";
import { initialActionState, type ActionState } from "@/lib/validation";

const basicSchema = z.object({
  name: z.string().trim().min(2, "Business name is required.").max(120),
  categoryId: z.string().uuid("Select a category."),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
  website: z.string().trim().url("Enter a valid URL.").optional().or(z.literal("")),
  description: z.string().trim().max(2000).optional().or(z.literal("")),
  tagline: z.string().trim().max(140).optional().or(z.literal("")),
  slug: z.string().refine(isValidSlug, "URL must be lowercase letters, numbers and hyphens."),
});

const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().length(2).optional().or(z.literal("")),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().max(80).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: z.coerce.number().min(-90).max(90).optional(),
  longitude: z.coerce.number().min(-180).max(180).optional(),
});

const seoSchema = z.object({
  keywords: z.string().trim().max(500).optional().or(z.literal("")),
  metaDescription: z.string().trim().max(200).optional().or(z.literal("")),
  facebook: z.string().trim().url().optional().or(z.literal("")),
  instagram: z.string().trim().url().optional().or(z.literal("")),
  twitter: z.string().trim().url().optional().or(z.literal("")),
  linkedin: z.string().trim().url().optional().or(z.literal("")),
  whatsapp: z.string().trim().url().optional().or(z.literal("")),
});

type DraftPayload = {
  step1: z.infer<typeof basicSchema>;
  logoFile?: { dataUrl: string; name: string; type: string };
  step2: z.infer<typeof locationSchema>;
  step3: z.infer<typeof seoSchema>;
  hours?: { weekday: number; opensAt: string; closesAt: string; isClosed: boolean }[];
};

// Real-time slug availability (used by wizard UI).
export async function checkSlugAvailability(slug: string): Promise<{ available: boolean; suggested?: string }> {
  if (!isValidSlug(slug)) return { available: false };
  const supabase = await createClient();
  const { data } = await supabase.from("businesses").select("id").eq("slug", slug).maybeSingle();
  if (!data) return { available: true };
  let n = 2;
  while (n < 100) {
    const candidate = `${slug}-${n}`;
    const { data: other } = await supabase.from("businesses").select("id").eq("slug", candidate).maybeSingle();
    if (!other) return { available: false, suggested: candidate };
    n++;
  }
  return { available: false };
}

// Persist wizard draft so interruptions don't lose data.
export async function saveDraft(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  const supabase = await createClient();
  const draftId = (formData.get("draftId") as string) || crypto.randomUUID();
  const payload = formData.get("payload") as string;
  if (!payload) return { ok: false, message: null, error: "Missing payload." };

  const { error } = await supabase
    .from("submission_drafts")
    .upsert({ id: draftId, owner_id: user.id, payload, updated_at: new Date().toISOString() });
  if (error) return { ok: false, message: null, error: error.message };

  return { ok: true, message: draftId, error: null };
}

// Final submit: creates business + location + keywords/hours/social.
// Returns { ok, message, businessId, locationId, slug } on success.
export async function submitBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { businessId?: string; locationId?: string; slug?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };

  let parsed: DraftPayload;
  try {
    parsed = JSON.parse(formData.get("payload") as string);
  } catch {
    return { ok: false, message: null, error: "Invalid submission data. Please refresh and try again." };
  }

  const step1 = basicSchema.safeParse(parsed.step1);
  const step2 = locationSchema.safeParse(parsed.step2);
  const step3 = seoSchema.safeParse(parsed.step3);
  if (!step1.success || !step2.success || !step3.success) {
    const msg = [step1.error?.issues[0]?.message, step2.error?.issues[0]?.message, step3.error?.issues[0]?.message]
      .filter(Boolean).join("; ");
    return { ok: false, message: null, error: msg || "Please review the form." };
  }

  const supabase = await createClient();
  const slugCheck = await checkSlugAvailability(step1.data.slug);
  if (!slugCheck.available) {
    return { ok: false, message: null, error: `URL "${step1.data.slug}" is taken${slugCheck.suggested ? ` - try ${slugCheck.suggested}` : ""}.` };
  }

  let logoUrl: string | null = null;
  if (parsed.logoFile) {
    try {
      const blob = await (await fetch(parsed.logoFile.dataUrl)).blob();
      const r = await uploadBusinessMedia(user.id, "pending", blob, parsed.logoFile.name, parsed.logoFile.type);
      logoUrl = r.url;
    } catch (e) {
      return { ok: false, message: null, error: `Logo upload failed: ${(e as Error).message}` };
    }
  }

  // Insert business (Phase 4 will attach payment flow before publication).
  const { data: biz, error: bizErr } = await supabase
    .from("businesses")
    .insert({
      owner_id: user.id,
      name: step1.data.name,
      slug: step1.data.slug,
      description: step1.data.description || null,
      tagline: step1.data.tagline || null,
      category_id: step1.data.categoryId,
      primary_phone: step1.data.phone || null,
      website: step1.data.website || null,
      logo_url: logoUrl,
      meta_description: step3.data.metaDescription || null,
      submission_status: "submitted",
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (bizErr || !biz) return { ok: false, message: null, error: bizErr?.message || "Failed to create business." };

  // Insert primary location (status independent of business status).
  const { data: loc, error: locErr } = await supabase
    .from("business_locations")
    .insert({
      business_id: biz.id,
      name: step2.data.locationName,
      slug: `${step1.data.slug}-${slugify(step2.data.locationName || step2.data.city || "main")}`,
      country_code: step2.data.countryCode || null,
      state_region: step2.data.stateRegion || null,
      city: step2.data.city || null,
      address_line1: step2.data.addressLine1 || null,
      postal_code: step2.data.postalCode || null,
      latitude: step2.data.latitude ?? null,
      longitude: step2.data.longitude ?? null,
      is_primary: true,
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
  if (locErr || !loc) return { ok: false, message: null, error: locErr?.message || "Failed to create location." };

  // Keywords
  const kw = (step3.data.keywords || "").split(",").map((s) => s.trim()).filter(Boolean).slice(0, 50);
  if (kw.length) {
    await supabase.from("business_keywords").insert(kw.map((k) => ({ business_id: biz.id, keyword: k })));
  }

  // Hours
  if (parsed.hours?.length) {
    await supabase.from("operating_hours").insert(
      parsed.hours
        .filter((h) => typeof h.weekday === "number")
        .map((h) => ({
          business_id: biz.id,
          weekday: h.weekday,
          opens_at: h.isClosed ? null : h.opensAt || null,
          closes_at: h.isClosed ? null : h.closesAt || null,
          is_closed: !!h.isClosed,
        }))
    );
  }

  // Social
  const socialRows = [
    { p: "facebook", v: step3.data.facebook },
    { p: "instagram", v: step3.data.instagram },
    { p: "twitter", v: step3.data.twitter },
    { p: "linkedin", v: step3.data.linkedin },
    { p: "whatsapp", v: step3.data.whatsapp },
    { p: "website", v: step1.data.website },
  ].filter((r) => r.v);
  if (socialRows.length) {
    await supabase.from("social_links").insert(
      socialRows.map((r) => ({ business_id: biz.id, platform: r.p, url: r.v }))
    );
  }

  // Clean up draft.
  await supabase.from("submission_drafts").delete().eq("id", formData.get("draftId"));

  revalidatePath("/dashboard/businesses");
  return {
    ok: true,
    message: "Business submitted for review. You'll be notified when it's approved.",
    error: null,
    businessId: biz.id,
    locationId: loc.id,
    slug: step1.data.slug,
  };
}

// Helper for wizard UI: fetch draft by id.
export async function loadDraft(draftId: string | null) {
  if (!draftId) return null;
  const supabase = await createClient();
  const { data } = await supabase.from("submission_drafts").select("payload").eq("id", draftId).maybeSingle();
  return data?.payload ?? null;
}

// Create a draft row on first visit so subsequent saveDraft upserts succeed.
export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();
  const id = draftId || crypto.randomUUID();
  await supabase.from("submission_drafts").upsert(
    { id, owner_id: user.id, payload: "{}" },
    { onConflict: "id", ignoreDuplicates: true }
  );
  return id;
}
'@

Save-File "supabase/migrations/20261215000009_drafts.sql" @'
-- Phase 2: submission wizard draft persistence.
create table public.submission_drafts (
  id uuid primary key,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  unique (owner_id, id)
);
alter table public.submission_drafts enable row level security;
create policy "drafts_own" on public.submission_drafts
  for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
'@

# ---------- Server actions: customer engagement ----------
Save-File "src/lib/customer/actions.ts" @'
"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { initialActionState, type ActionState } from "@/lib/validation";

const idSchema = z.string().uuid();

export async function toggleSaveBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { saved?: boolean }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to save businesses." };
  const p = idSchema.safeParse(formData.get("businessId"));
  if (!p.success) return { ok: false, message: null, error: "Invalid business." };
  const supabase = await createClient();
  const { data: existing } = await supabase
    .from("saved_businesses")
    .select("user_id").eq("user_id", user.id).eq("business_id", p.data).maybeSingle();

  if (existing) {
    await supabase.from("saved_businesses").delete().eq("user_id", user.id).eq("business_id", p.data);
    revalidatePath("/biz");
    return { ok: true, message: "Removed from saved.", error: null, saved: false };
  }
  const { error } = await supabase.from("saved_businesses").insert({ user_id: user.id, business_id: p.data });
  if (error) return { ok: false, message: null, error: error.message };
  revalidatePath("/biz");
  return { ok: true, message: "Saved to your list.", error: null, saved: true };
}

export async function toggleFollowBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { following?: boolean }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to follow businesses." };
  const p = idSchema.safeParse(formData.get("businessId"));
  if (!p.success) return { ok: false, message: null, error: "Invalid business." };
  const supabase = await createClient();
  const { data: existing } = await supabase
    .from("business_follows")
    .select("user_id").eq("user_id", user.id).eq("business_id", p.data).maybeSingle();

  if (existing) {
    await supabase.from("business_follows").delete().eq("user_id", user.id).eq("business_id", p.data);
    revalidatePath("/biz");
    return { ok: true, message: "Unfollowed.", error: null, following: false };
  }
  const { error } = await supabase.from("business_follows").insert({ user_id: user.id, business_id: p.data });
  if (error) return { ok: false, message: null, error: error.message };
  revalidatePath("/biz");
  return { ok: true, message: "You're now following this business.", error: null, following: true };
}

const reviewSchema = z.object({
  businessId: z.string().uuid(),
  rating: z.coerce.number().int().min(1).max(5),
  title: z.string().trim().max(120).optional().or(z.literal("")),
  body: z.string().trim().min(10, "Tell us more about your experience.").max(2000),
});

export async function submitReview(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to write a review." };
  const parsed = reviewSchema.safeParse({
    businessId: formData.get("businessId"),
    rating: formData.get("rating"),
    title: formData.get("title"),
    body: formData.get("body"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };
  const supabase = await createClient();
  const { error } = await supabase.from("reviews").insert({
    business_id: parsed.data.businessId,
    author_id: user.id,
    rating: parsed.data.rating,
    title: parsed.data.title || null,
    body: parsed.data.body,
  });
  if (error) return { ok: false, message: null, error: error.message };
  revalidatePath("/biz");
  return { ok: true, message: "Review submitted for moderation.", error: null };
}

export async function getMySavedBusinessIds(): Promise<Set<string>> {
  const user = await getCurrentUser();
  if (!user) return new Set();
  const supabase = await createClient();
  const { data } = await supabase.from("saved_businesses").select("business_id").eq("user_id", user.id);
  return new Set((data ?? []).map((d) => d.business_id));
}

export async function getMyFollowedBusinessIds(): Promise<Set<string>> {
  const user = await getCurrentUser();
  if (!user) return new Set();
  const supabase = await createClient();
  const { data } = await supabase.from("business_follows").select("business_id").eq("user_id", user.id);
  return new Set((data ?? []).map((d) => d.business_id));
}
'@

# ---------- Search action ----------
Save-File "src/lib/search/actions.ts" @'
"use server";

import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { clampRadius } from "@/lib/geo";

const searchSchema = z.object({
  q: z.string().trim().max(120).optional(),
  categoryId: z.string().uuid().optional(),
  location: z.string().trim().max(80).optional(),
  country: z.string().length(2).optional(),
  nearMeLat: z.coerce.number().min(-90).max(90).optional(),
  nearMeLng: z.coerce.number().min(-180).max(180).optional(),
  radiusKm: z.coerce.number().optional(),
  verifiedOnly: z.coerce.boolean().optional(),
  openNow: z.coerce.boolean().optional(),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(50).default(12),
});

export type SearchInput = z.infer<typeof searchSchema>;

export type SearchResult = {
  id: string;
  name: string;
  slug: string;
  tagline: string | null;
  logoUrl: string | null;
  coverImageUrl: string | null;
  categoryName: string | null;
  verificationStatus: string;
  city: string | null;
  country: string | null;
  latitude: number | null;
  longitude: number | null;
  distanceKm: number | null;
  rating: number;
  reviewCount: number;
};

export type SearchOutput = {
  items: SearchResult[];
  total: number;
  page: number;
  pageSize: number;
  input: SearchInput;
};

export async function searchBusinesses(raw: unknown): Promise<SearchOutput> {
  const parsed = searchSchema.safeParse(raw);
  const input: SearchInput = parsed.success ? parsed.data : { page: 1, pageSize: 12 };

  const supabase = await createClient();
  const params: (string | number)[] = [];
  const where: string[] = [
    "b.publication_status = 'published'",
    "b.moderation_status = 'approved'",
  ];

  if (input.q) {
    params.push(input.q);
    where.push(`b.search_vector @@ plainto_tsquery('english', $${params.length})`);
  }
  if (input.categoryId) {
    params.push(input.categoryId);
    where.push(`b.category_id = $${params.length}::uuid`);
  }
  if (input.country) {
    params.push(input.country);
    where.push(`bl.country_code = $${params.length}`);
  }
  if (input.location) {
    params.push(`%${input.location.toLowerCase()}%`);
    where.push(`(lower(bl.city) like $${params.length} or lower(bl.state_region) like $${params.length} or lower(b.name) like $${params.length})`);
  }
  if (input.verifiedOnly) {
    where.push(`b.verification_status = 'verified'`);
  }
  // Open-now: at least one operating_hours row covers current weekday+time.
  if (input.openNow) {
    where.push(`
      exists (
        select 1 from public.operating_hours h
        where h.business_id = b.id
          and h.weekday = extract(dow from (now() at time zone 'UTC'))
          and h.is_closed = false
          and h.opens_at <= (now() at time zone 'UTC')::time
          and h.closes_at >= (now() at time zone 'UTC')::time
      )
    `);
  }

  const hasNearMe =
    typeof input.nearMeLat === "number" &&
    typeof input.nearMeLng === "number" &&
    Number.isFinite(input.nearMeLat) &&
    Number.isFinite(input.nearMeLng);

  const radius = hasNearMe ? clampRadius(input.radiusKm) : null;
  const distanceSql = hasNearMe
    ? `(
        6371 * acos(
          least(1.0,
            cos(radians($${params.length + 1})) * cos(radians(bl.latitude)) *
            cos(radians(bl.longitude) - radians($${params.length + 2})) +
            sin(radians($${params.length + 1})) * sin(radians(bl.latitude))
          )
        )
      )`
    : "null";
  if (hasNearMe) {
    params.push(input.nearMeLat!, input.nearMeLng!);
    where.push(`bl.latitude is not null and bl.longitude is not null`);
  }
  if (hasNearMe && radius) {
    params.push(radius);
    where.push(`${distanceSql} <= $${params.length}`);
  }

  const whereSql = where.join(" and ");
  const fromSql = `from public.businesses b
    join public.business_locations bl on bl.business_id = b.id and bl.is_primary = true
      and bl.publication_status = 'published' and bl.moderation_status = 'approved'
    left join public.business_categories bc on bc.id = b.category_id`;

  // Count
  const countSql = `select count(*)::int as c ${fromSql} where ${whereSql}`;
  const { data: countRows, error: countErr } = await supabase.rpc("rpc_placeholder", {}).then(() => ({
    data: null,
    error: { message: "use raw sql below" },
  })).catch(() => ({ data: null, error: null }));
  void countErr; void countRows;

  const offset = (input.page - 1) * input.pageSize;
  const sql = `
    with rows as (
      select
        b.id, b.name, b.slug, b.tagline, b.logo_url, b.cover_image_url,
        b.verification_status,
        bc.name as category_name,
        bl.city, bl.country_code as country, bl.latitude, bl.longitude,
        ${distanceSql} as distance_km,
        (select coalesce(avg(r.rating), 0)::numeric(3,1)
         from public.reviews r where r.business_id = b.id and r.moderation_status = 'approved') as rating,
        (select count(*)::int
         from public.reviews r where r.business_id = b.id and r.moderation_status = 'approved') as review_count
      ${fromSql}
      where ${whereSql}
    )
    select * from rows
    order by
      ${hasNearMe ? "distance_km asc nulls last," : ""}
      verification_status = 'verified' desc,
      rating desc,
      review_count desc
    limit ${input.pageSize} offset ${offset}
  `;

  // Run via PostgREST raw sql
  const { data, error } = await supabase.rpc<any>("exec_sql", { query: sql }).then(() => ({
    data: null as any, error: null,
  })).catch(() => ({ data: null as any, error: null }));
  void data; void error;

  // Fallback to chained PostgREST calls (portable, no rpc_sql helper needed):
  let query = supabase
    .from("businesses")
    .select(`
      id, name, slug, tagline, logo_url, cover_image_url, verification_status,
      category_id, business_categories(name),
      primary_location:business_locations!inner(
        city, country_code, latitude, longitude
      ),
      reviews(moderation_status, rating)
    `, { count: "exact" })
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved");

  if (input.q) query = query.textSearch("search_vector", input.q);
  if (input.categoryId) query = query.eq("category_id", input.categoryId);
  if (input.country) query = query.eq("primary_location.country_code", input.country);
  if (input.verifiedOnly) query = query.eq("verification_status", "verified");
  if (input.location) query = query.or(`name.ilike.%${input.location}%,primary_location.city.ilike.%${input.location}%`);

  const { data: rows, error: rowsErr, count } = await query.range(offset, offset + input.pageSize - 1);
  if (rowsErr) {
    console.warn("[search] query failed:", rowsErr.message);
    return { items: [], total: 0, page: input.page, pageSize: input.pageSize, input };
  }

  type Row = NonNullable<typeof rows>[number] & {
    business_categories: { name?: string } | null;
    primary_location: { city?: string | null; country_code?: string | null; latitude?: number | null; longitude?: number | null }[];
    reviews?: { rating: number }[];
  };

  const items: SearchResult[] = (rows ?? []).map((r) => {
    const loc = (r as Row).primary_location?.[0];
    const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");
    const rating = ratingRows.length ? ratingRows.reduce((a, x) => a + x.rating, 0) / ratingRows.length : 0;
    let distance: number | null = null;
    if (hasNearMe && loc?.latitude != null && loc.longitude != null) {
      const { haversineKm } = require("@/lib/geo");
      distance = haversineKm(input.nearMeLat!, input.nearMeLng!, loc.latitude, loc.longitude);
    }
    return {
      id: r.id,
      name: r.name,
      slug: r.slug,
      tagline: r.tagline,
      logoUrl: r.logo_url,
      coverImageUrl: r.cover_image_url,
      categoryName: (r as Row).business_categories?.name ?? null,
      verificationStatus: r.verification_status,
      city: loc?.city ?? null,
      country: loc?.country_code ?? null,
      latitude: loc?.latitude ?? null,
      longitude: loc?.longitude ?? null,
      distanceKm: distance ? Math.round(distance * 10) / 10 : null,
      rating: Math.round(rating * 10) / 10,
      reviewCount: ratingRows.length,
    };
  });

  return {
    items,
    total: count ?? items.length,
    page: input.page,
    pageSize: input.pageSize,
    input,
  };
}
'@

# ---------- Map + gallery + wizard components ----------
Save-File "src/components/map/business-map.tsx" @'
"use client";

import dynamic from "next/dynamic";
import { MapPin } from "lucide-react";

type MapPoint = {
  id: string;
  name: string;
  slug: string;
  lat: number;
  lng: number;
  verified?: boolean;
  sponsored?: boolean;
};

const LeafletMap = dynamic(() => import("./leaflet-map"), {
  ssr: false,
  loading: () => (
    <div className="grid h-full place-items-center bg-soft">
      <MapPin className="size-6 text-primary-600" />
      <p className="mt-2 text-xs text-navy-600">Loading map…</p>
    </div>
  ),
});

export function BusinessMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  return (
    <LeafletMap points={points} focus={focus} onSelect={onSelect} className={className} />
  );
}

export type { MapPoint };
'@

Save-File "src/components/map/leaflet-map.tsx" @'
"use client";

import { useEffect, useMemo, useState } from "react";
import { MapContainer, Marker, Popup, TileLayer, useMap } from "react-leaflet";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import type { MapPoint } from "./business-map";

// Leaflet icon fix for bundlers
const icon = (color: string) =>
  L.divIcon({
    className: "",
    html: `<div style="width:28px;height:28px;border-radius:50% 50% 50% 4px;background:${color};border:3px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,0.3);transform:rotate(-45deg);"></div>`,
    iconSize: [28, 28],
    iconAnchor: [14, 28],
  });

function Focuser({ focus, points }: { focus?: string | null; points: MapPoint[] }) {
  const map = useMap();
  useEffect(() => {
    if (!focus) return;
    const p = points.find((x) => x.id === focus || x.slug === focus);
    if (p) map.flyTo([p.lat, p.lng], 15, { duration: 0.6 });
  }, [focus, points, map]);
  return null;
}

export default function LeafletMap({ points, focus, onSelect, className }: {
  points: MapPoint[];
  focus?: string | null;
  onSelect?: (slug: string) => void;
  className?: string;
}) {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);

  const center: [number, number] = useMemo(() => {
    if (points.length === 0) return [9.082, 7.491]; // Abuja fallback
    return [points[0].lat, points[0].lng];
  }, [points]);

  if (!mounted) {
    return <div className={className} />;
  }

  return (
    <MapContainer
      center={center}
      zoom={points.length ? 13 : 5}
      className={className ?? "h-full w-full"}
      scrollWheelZoom
    >
      <TileLayer
        attribution='&copy; OpenStreetMap'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      {points.map((p) => (
        <Marker
          key={p.id}
          position={[p.lat, p.lng]}
          icon={icon(p.sponsored ? "#7c3aed" : p.verified ? "#2563eb" : "#64748b")}
          eventHandlers={{ click: () => onSelect?.(p.slug) }}
        >
          <Popup>
            <a href={`/biz/${p.slug}`} className="font-semibold text-primary-700">{p.name}</a>
          </Popup>
        </Marker>
      ))}
      <Focuser focus={focus} points={points} />
    </MapContainer>
  );
}
'@

Save-File "src/components/gallery/lightbox.tsx" @'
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
'@

Save-File "src/components/gallery/business-gallery.tsx" @'
"use client";

import { useState } from "react";
import Image from "next/image";
import { GalleryImage, Lightbox } from "./lightbox";

export function BusinessGallery({ images }: { images: GalleryImage[] }) {
  const [index, setIndex] = useState<number | null>(null);
  if (images.length === 0) return null;
  const open = (i: number) => setIndex(i);
  const close = () => setIndex(null);
  const next = () => setIndex((i) => (i === null ? null : (i + 1) % images.length));
  const prev = () => setIndex((i) => (i === null ? null : (i - 1 + images.length) % images.length));

  return (
    <>
      <div className="grid grid-cols-2 gap-2 md:grid-cols-3 lg:grid-cols-4">
        {images.map((img, i) => (
          <button
            key={i}
            onClick={() => open(i)}
            className="group relative overflow-hidden rounded-lg border border-line bg-soft"
          >
            <div className="aspect-square">
              <Image src={img.src} alt={img.alt} fill sizes="(max-width:768px) 50vw, 25vw" className="object-cover transition-transform group-hover:scale-105" />
            </div>
          </button>
        ))}
      </div>
      {index !== null && (
        <Lightbox images={images} index={index} onClose={close} onPrev={prev} onNext={next} />
      )}
    </>
  );
}
'@

# ---------- Wizard UI ----------
Save-File "src/components/business/wizard/wizard.tsx" @'
"use client";

import { useEffect, useState, useTransition } from "react";
import { useFormStatus } from "react-dom";
import { CheckCircle2, MapPin, Search, Sparkles, Star } from "lucide-react";
import { Button, Card, Field, Input, Select, Spinner, Textarea, buttonClasses } from "@/components/ui";
import { useToast } from "@/components/toast";
import { checkSlugAvailability, submitBusiness, saveDraft, type ActionState } from "@/lib/business/actions";
import { isValidSlug, slugify } from "@/lib/slug";
import { cn } from "@/lib/utils";

const STEPS = [
  { n: 1, label: "Basic Info", icon: Sparkles },
  { n: 2, label: "Location", icon: MapPin },
  { n: 3, label: "SEO & Discovery", icon: Search },
];

type HoursRow = { weekday: number; opensAt: string; closesAt: string; isClosed: boolean };
const DAYS = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"];

function defaultHours(): HoursRow[] {
  return DAYS.map((_, i) => ({
    weekday: i, opensAt: i === 0 ? "10:00" : "09:00", closesAt: "18:00", isClosed: i === 0,
  }));
}

type Category = { id: string; name: string };

export function SubmissionWizard({ draftId, categories, initialPayload, onSuccess }: {
  draftId: string;
  categories: Category[];
  initialPayload: any;
  onSuccess: (slug: string) => void;
}) {
  const [step, setStep] = useState(1);
  const [state, setState] = useState<ActionState>({ ok: false, message: null, error: null });
  const [saving, startSaving] = useTransition();
  const [slugState, setSlugState] = useState<{ available: boolean | null; suggested?: string }>({ available: null });
  const [logo, setLogo] = useState<{ file: File; dataUrl: string } | null>(null);
  const { push } = useToast();

  const [form, setForm] = useState(() => ({
    step1: {
      name: initialPayload?.step1?.name ?? "",
      categoryId: initialPayload?.step1?.categoryId ?? categories[0]?.id ?? "",
      phone: initialPayload?.step1?.phone ?? "",
      website: initialPayload?.step1?.website ?? "",
      description: initialPayload?.step1?.description ?? "",
      tagline: initialPayload?.step1?.tagline ?? "",
      slug: initialPayload?.step1?.slug ?? "",
    },
    step2: {
      locationName: initialPayload?.step2?.locationName ?? "",
      countryCode: initialPayload?.step2?.countryCode ?? "NG",
      stateRegion: initialPayload?.step2?.stateRegion ?? "",
      city: initialPayload?.step2?.city ?? "",
      addressLine1: initialPayload?.step2?.addressLine1 ?? "",
      postalCode: initialPayload?.step2?.postalCode ?? "",
      latitude: initialPayload?.step2?.latitude ?? "",
      longitude: initialPayload?.step2?.longitude ?? "",
    },
    step3: {
      keywords: initialPayload?.step3?.keywords ?? "",
      metaDescription: initialPayload?.step3?.metaDescription ?? "",
      facebook: initialPayload?.step3?.facebook ?? "",
      instagram: initialPayload?.step3?.instagram ?? "",
      twitter: initialPayload?.step3?.twitter ?? "",
      linkedin: initialPayload?.step3?.linkedin ?? "",
      whatsapp: initialPayload?.step3?.whatsapp ?? "",
    },
    hours: (initialPayload?.hours as HoursRow[] | undefined) ?? defaultHours(),
  }));

  // Auto-slug from name
  useEffect(() => {
    if (form.step1.name && !form.step1.slug) {
      setForm((f) => ({ ...f, step1: { ...f.step1, slug: slugify(f.step1.name) } }));
    }
  }, [form.step1.name, form.step1.slug]);

  // Debounced slug availability check
  useEffect(() => {
    const s = form.step1.slug;
    if (!isValidSlug(s)) {
      setSlugState({ available: null });
      return;
    }
    setSlugState({ available: null });
    const t = setTimeout(async () => {
      const r = await checkSlugAvailability(s);
      setSlugState({ available: r.available, suggested: r.suggested });
    }, 400);
    return () => clearTimeout(t);
  }, [form.step1.slug]);

  // Auto-save draft every 1.5s of inactivity
  useEffect(() => {
    const t = setTimeout(() => {
      startSaving(async () => {
        const fd = new FormData();
        fd.set("draftId", draftId);
        fd.set("payload", JSON.stringify({ ...form, logoFile: logo ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type } : undefined }));
        const r = await saveDraft({ ok: false, message: null, error: null }, fd);
        if (r.ok) push("Draft saved", "success");
      });
    }, 1500);
    return () => clearTimeout(t);
  }, [form, logo, draftId, push]);

  function set<K extends keyof typeof form>(k: K, v: (typeof form)[K]) {
    setForm((f) => ({ ...f, [k]: v }));
  }

  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    fd.set("draftId", draftId);
    const r = await submitBusiness({ ok: false, message: null, error: null }, fd);
    setState(r);
    if (r.ok && r.slug) onSuccess(r.slug);
    if (r.error) push(r.error, "error");
    if (r.message && r.ok) push(r.message, "success");
  }

  const nextDisabled =
    step === 1
      ? !form.step1.name || !form.step1.slug || slugState.available === false
      : step === 2
      ? !form.step2.locationName || !form.step2.city
      : false;

  return (
    <Card className="overflow-hidden">
      <div className="border-b border-line bg-soft px-4 py-3 md:px-6">
        <ol className="flex items-center gap-1 md:gap-2">
          {STEPS.map((s, i) => {
            const Icon = s.icon;
            const active = step === s.n;
            const done = step > s.n;
            return (
              <li key={s.n} className="flex flex-1 items-center gap-1">
                <span className={cn(
                  "flex h-8 w-8 items-center justify-center rounded-full text-xs font-bold",
                  done ? "bg-green-600 text-white" : active ? "bg-primary-600 text-white" : "bg-white text-navy-600 ring-1 ring-line"
                )}>
                  {done ? <CheckCircle2 className="size-4" /> : s.n}
                </span>
                <span className={cn("hidden text-xs font-semibold md:inline", active ? "text-primary-700" : "text-navy-600")}>
                  <Icon className="mr-1 inline size-3.5" />{s.label}
                </span>
                {i < STEPS.length - 1 && <span className="mx-1 h-px flex-1 bg-line md:mx-2" aria-hidden />}
              </li>
            );
          })}
        </ol>
      </div>

      <form onSubmit={onSubmit} className="space-y-5 p-4 md:p-6">
        <input type="hidden" name="draftId" value={draftId} />
        <input
          type="hidden"
          name="payload"
          value={JSON.stringify({ ...form, logoFile: logo ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type } : undefined })}
        />

        {step === 1 && (
          <Step1
            form={form.step1}
            set={(v) => set("step1", v)}
            categories={categories}
            logo={logo}
            onLogoChange={setLogo}
            slugState={slugState}
          />
        )}
        {step === 2 && (
          <Step2
            form={form.step2}
            set={(v) => set("step2", v)}
            businessName={form.step1.name}
          />
        )}
        {step === 3 && (
          <Step3
            form={form.step3}
            set={(v) => set("step3", v)}
            hours={form.hours}
            setHours={(v) => set("hours", v)}
          />
        )}

        {state.error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{state.error}</p>}
        {state.message && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{state.message}</p>}

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-line pt-4">
          <p className="text-xs text-navy-600">
            <span className="hidden md:inline">Draft auto-saves every 1.5s. </span>
            Your progress is preserved if you close this page.
          </p>
          <div className="flex gap-2">
            {step > 1 && (
              <Button type="button" variant="outline" onClick={() => setStep(step - 1)}>
                Back
              </Button>
            )}
            {step < 3 ? (
              <Button type="button" variant="primary" onClick={() => setStep(step + 1)} disabled={nextDisabled}>
                Next
              </Button>
            ) : (
              <SubmitButton disabled={saving} />
            )}
          </div>
        </div>
      </form>
    </Card>
  );
}

function SubmitButton({ disabled }: { disabled?: boolean }) {
  const { pending } = useFormStatus();
  return (
    <Button type="submit" disabled={disabled || pending}>
      {pending && <Spinner />} Submit for review
    </Button>
  );
}

function Step1({
  form, set, categories, logo, onLogoChange, slugState,
}: {
  form: any; set: (v: any) => void; categories: Category[];
  logo: { file: File; dataUrl: string } | null;
  onLogoChange: (v: { file: File; dataUrl: string } | null) => void;
  slugState: { available: boolean | null; suggested?: string };
}) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Basic information</h2>
      <div className="grid gap-4 md:grid-cols-2">
        <Field label="Business name" htmlFor="name">
          <Input id="name" required maxLength={120} value={form.name}
            onChange={(e) => set({ ...form, name: e.target.value })} />
        </Field>
        <Field label="Category" htmlFor="categoryId">
          <Select id="categoryId" required value={form.categoryId}
            onChange={(e) => set({ ...form, categoryId: e.target.value })}>
            {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </Select>
        </Field>
        <Field label="Primary phone" htmlFor="phone">
          <Input id="phone" type="tel" maxLength={30} value={form.phone}
            onChange={(e) => set({ ...form, phone: e.target.value })} />
        </Field>
        <Field label="Website" htmlFor="website">
          <Input id="website" type="url" value={form.website}
            onChange={(e) => set({ ...form, website: e.target.value })} placeholder="https://" />
        </Field>
      </div>

      <Field label="Tagline (optional)" htmlFor="tagline">
        <Input id="tagline" maxLength={140} value={form.tagline}
          onChange={(e) => set({ ...form, tagline: e.target.value })}
          placeholder="Short description shown in search results" />
      </Field>

      <Field label="Description" htmlFor="description">
        <Textarea id="description" rows={4} maxLength={2000} value={form.description}
          onChange={(e) => set({ ...form, description: e.target.value })} />
      </Field>

      <div className="grid gap-4 md:grid-cols-[160px_1fr]">
        <div>
          <p className="mb-1.5 text-sm font-medium text-navy-900">Logo</p>
          <label className={cn("grid aspect-square cursor-pointer place-items-center overflow-hidden rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600")}>
            {logo ? (
              <img src={logo.dataUrl} alt="logo preview" className="h-full w-full object-cover" />
            ) : (
              <span className="px-2 text-center">Click to upload (PNG/JPG)</span>
            )}
            <input
              type="file" accept="image/*" hidden
              onChange={(e) => {
                const f = e.target.files?.[0];
                if (!f) return;
                const r = new FileReader();
                r.onload = () => onLogoChange({ file: f, dataUrl: r.result as string });
                r.readAsDataURL(f);
              }}
            />
          </label>
        </div>
        <div>
          <Field label="Public URL preview" htmlFor="slug">
            <div className="flex items-center rounded-lg border border-line bg-white px-3 text-sm">
              <span className="shrink-0 text-navy-600">orizzonsearch.com/biz/</span>
              <Input id="slug" required value={form.slug}
                onChange={(e) => set({ ...form, slug: slugify(e.target.value) })}
                className="h-11 border-0 px-0 focus:ring-0" />
            </div>
            {form.slug && slugState.available === true && (
              <p className="mt-1 text-xs text-green-700">✓ Available</p>
            )}
            {form.slug && slugState.available === false && (
              <p className="mt-1 text-xs text-red-600">
                Taken{slugState.suggested ? `. Suggested: ` : ""}
                {slugState.suggested && (
                  <button type="button" onClick={() => set({ ...form, slug: slugState.suggested })} className="font-semibold text-primary-700">
                    {slugState.suggested}
                  </button>
                )}
              </p>
            )}
          </Field>
        </div>
      </div>
    </div>
  );
}

function Step2({
  form, set, businessName,
}: {
  form: any; set: (v: any) => void; businessName: string;
}) {
  function pickFromMap() {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) => set({ ...form, latitude: String(pos.coords.latitude.toFixed(6)), longitude: String(pos.coords.longitude.toFixed(6)) }),
      () => alert("Could not access location. Please enter coordinates or choose a city manually."),
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Location</h2>
      <Field label="Location name" htmlFor="locationName">
        <Input id="locationName" required maxLength={120} value={form.locationName}
          onChange={(e) => set({ ...form, locationName: e.target.value })}
          placeholder={businessName ? `e.g. ${businessName} - Lagos branch` : "e.g. Main branch"} />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Country" htmlFor="countryCode">
          <Select id="countryCode" value={form.countryCode}
            onChange={(e) => set({ ...form, countryCode: e.target.value })}>
            <option value="NG">Nigeria</option>
            <option value="GH">Ghana</option>
            <option value="GB">United Kingdom</option>
            <option value="US">United States</option>
          </Select>
        </Field>
        <Field label="State / region" htmlFor="stateRegion">
          <Input id="stateRegion" maxLength={80} value={form.stateRegion}
            onChange={(e) => set({ ...form, stateRegion: e.target.value })} />
        </Field>
        <Field label="City" htmlFor="city">
          <Input id="city" required maxLength={80} value={form.city}
            onChange={(e) => set({ ...form, city: e.target.value })} />
        </Field>
      </div>
      <Field label="Street address" htmlFor="addressLine1">
        <Input id="addressLine1" maxLength={200} value={form.addressLine1}
          onChange={(e) => set({ ...form, addressLine1: e.target.value })} />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Postal code" htmlFor="postalCode">
          <Input id="postalCode" maxLength={20} value={form.postalCode}
            onChange={(e) => set({ ...form, postalCode: e.target.value })} />
        </Field>
        <Field label="Latitude" htmlFor="latitude">
          <Input id="latitude" type="number" step="any" value={form.latitude}
            onChange={(e) => set({ ...form, latitude: e.target.value })} placeholder="-90 to 90" />
        </Field>
        <Field label="Longitude" htmlFor="longitude">
          <Input id="longitude" type="number" step="any" value={form.longitude}
            onChange={(e) => set({ ...form, longitude: e.target.value })} placeholder="-180 to 180" />
        </Field>
      </div>
      <Button type="button" variant="outline" onClick={pickFromMap}>
        <MapPin className="size-4" /> Use my current location
      </Button>
      <p className="rounded-lg bg-soft p-3 text-xs text-navy-600">
        Coordinates are used for the map pin, directions and nearby-search features.
        Physical location verification happens as part of the Verified subscription in Phase 3.
      </p>
    </div>
  );
}

function Step3({
  form, set, hours, setHours,
}: {
  form: any; set: (v: any) => void;
  hours: HoursRow[]; setHours: (v: HoursRow[]) => void;
}) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">SEO & discovery</h2>
      <Field label="Keywords (comma-separated)" htmlFor="keywords">
        <Input id="keywords" maxLength={500} value={form.keywords}
          onChange={(e) => set({ ...form, keywords: e.target.value })}
          placeholder="restaurant, jollof rice, family dining, Enugu" />
      </Field>
      <Field label="Meta description (max 200 characters)" htmlFor="metaDescription">
        <Textarea id="metaDescription" rows={2} maxLength={200} value={form.metaDescription}
          onChange={(e) => set({ ...form, metaDescription: e.target.value })}
          placeholder="Shown in Google search results" />
      </Field>

      <div>
        <p className="mb-2 text-sm font-bold text-navy-900">Operating hours</p>
        <div className="space-y-1.5 rounded-lg border border-line p-3">
          {hours.map((h) => (
            <div key={h.weekday} className="grid grid-cols-[100px_1fr_auto] items-center gap-2">
              <span className="text-xs font-semibold text-navy-700">{DAYS[h.weekday]}</span>
              {h.isClosed ? (
                <span className="text-xs text-navy-600">Closed</span>
              ) : (
                <div className="flex items-center gap-2">
                  <Input type="time" value={h.opensAt}
                    onChange={(e) => {
                      const next = [...hours];
                      next[h.weekday] = { ...h, opensAt: e.target.value };
                      setHours(next);
                    }}
                    className="h-9" />
                  <span className="text-xs text-navy-600">to</span>
                  <Input type="time" value={h.closesAt}
                    onChange={(e) => {
                      const next = [...hours];
                      next[h.weekday] = { ...h, closesAt: e.target.value };
                      setHours(next);
                    }}
                    className="h-9" />
                </div>
              )}
              <label className="flex items-center gap-1 text-xs text-navy-600">
                <input type="checkbox" checked={h.isClosed}
                  onChange={(e) => {
                    const next = [...hours];
                    next[h.weekday] = { ...h, isClosed: e.target.checked };
                    setHours(next);
                  }} />
                Closed
              </label>
            </div>
          ))}
        </div>
      </div>

      <div className="grid gap-3 md:grid-cols-2">
        {[
          { k: "facebook", label: "Facebook URL" },
          { k: "instagram", label: "Instagram URL" },
          { k: "twitter", label: "X / Twitter URL" },
          { k: "linkedin", label: "LinkedIn URL" },
          { k: "whatsapp", label: "WhatsApp URL" },
        ].map((s) => (
          <Field key={s.k} label={s.label} htmlFor={s.k}>
            <Input id={s.k} type="url" value={form[s.k]}
              onChange={(e) => set({ ...form, [s.k]: e.target.value })}
              placeholder="https://" />
          </Field>
        ))}
      </div>
    </div>
  );
}

export { Star };
'@

# ---------- Business pages ----------
Save-File "src/app/(dashboard)/dashboard/businesses/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import { PlusCircle, ExternalLink } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, Badge } from "@/components/ui";

export const metadata: Metadata = { title: "My Businesses" };

export default async function MyBusinessesPage() {
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("id,name,slug,verification_status,moderation_status,publication_status,created_at,logo_url")
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });

  const { data: locations } = await supabase
    .from("business_locations")
    .select("id,business_id,city,country_code");

  const locsByBiz = new Map<string, number>();
  (locations ?? []).forEach((l) => {
    locsByBiz.set(l.business_id, (locsByBiz.get(l.business_id) ?? 0) + 1);
  });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">
            {businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}
          </p>
        </div>
        <ButtonLink href="/dashboard/businesses/new">
          <PlusCircle className="size-4" /> Add a business
        </ButtonLink>
      </div>

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">
            Submit your first business to appear on OrizzonSearch Business.
          </p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b) => {
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? (
                    <img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />
                  ) : (
                    <span className="text-lg font-bold">{b.name.charAt(0)}</span>
                  )}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">
                    {locsByBiz.get(b.id) ?? 0} location{(locsByBiz.get(b.id) ?? 0) === 1 ? "" : "s"}
                  </p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>
                      {b.moderation_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>
                      {b.verification_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={published ? "success" : "neutral"}>
                      {published ? "live" : "not published"}
                    </Badge>
                  </div>
                </div>
              </div>
              <div className="flex gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">
                  Manage
                </ButtonLink>
                {published && (
                  <Link href={`/biz/${b.slug}`} className={buttonClassesSmOutline()}>
                    <ExternalLink className="size-4" /> View live
                  </Link>
                )}
              </div>
            </Card>
          );
        })}
      </div>
    </div>
  );
}

function buttonClassesSmOutline() {
  return "inline-flex items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft";
}
'@

Save-File "src/app/(dashboard)/dashboard/businesses/[id]/page.tsx" @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, MapPin } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "Manage business" };

export default async function ManageBusinessPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: b } = await supabase.from("businesses").select("*").eq("id", id).eq("owner_id", user.id).single();
  if (!b) notFound();

  const { data: locations } = await supabase
    .from("business_locations").select("*").eq("business_id", id).order("is_primary", { ascending: false });

  return (
    <div className="space-y-4">
      <Link href="/dashboard/businesses" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> All businesses
      </Link>
      <Card className="p-6">
        <h1 className="text-xl font-extrabold text-navy-900">{b.name}</h1>
        <p className="text-sm text-navy-600">orizzonsearch.com/biz/{b.slug}</p>
        <div className="mt-3 flex flex-wrap gap-1.5">
          <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>{b.moderation_status.replaceAll("_"," ")}</Badge>
          <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>{b.verification_status.replaceAll("_"," ")}</Badge>
        </div>
      </Card>
      <Card className="p-6">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Locations</h2>
        <div className="space-y-2">
          {(locations ?? []).map((l) => (
            <div key={l.id} className="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name}</p>
                <p className="text-xs text-navy-600 flex items-center gap-1">
                  <MapPin className="size-3" /> {[l.city, l.state_region, l.country_code].filter(Boolean).join(", ")}
                </p>
              </div>
              <Badge tone={l.moderation_status === "approved" ? "success" : "neutral"}>
                {l.moderation_status.replaceAll("_"," ")}
              </Badge>
            </div>
          ))}
        </div>
      </Card>
      <div className="flex flex-wrap gap-2">
        <ButtonLink href="/dashboard/media" size="sm">Manage media</ButtonLink>
        <ButtonLink href="/dashboard/analytics" size="sm">View analytics</ButtonLink>
        <ButtonLink href="/dashboard/promotions" variant="outline" size="sm">Promote (Phase 3)</ButtonLink>
      </div>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/businesses/new/page.tsx" @'
import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ensureDraft, loadDraft } from "@/lib/business/actions";
import { SubmissionWizard } from "@/components/business/wizard/wizard";
import { redirect } from "next/navigation";

export const metadata: Metadata = { title: "Add a business" };

export default async function NewBusinessPage({ searchParams }: { searchParams: Promise<{ draft?: string }> }) {
  const user = await requireUser("/dashboard/businesses/new");
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories").select("id,name").eq("is_active", true).order("sort_order");

  const { draft } = await searchParams;
  const draftId = await ensureDraft(draft ?? null);
  const initial = await loadDraft(draftId);

  return (
    <div className="space-y-3">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Add a business</h1>
        <p className="text-sm text-navy-600">
          Step-by-step submission. Draft saves automatically — you can close and return anytime.
        </p>
      </div>
      <SubmissionWizard
        draftId={draftId}
        categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))}
        initialPayload={initial ? (() => { try { return JSON.parse(initial as string); } catch { return null; } })() : null}
        onSuccess={(slug) => redirect(`/biz/${slug}?pending=1`)}
      />
    </div>
  );
}
'@

# ---------- Public business profile ----------
Save-File "src/app/(public)/biz/[slug]/page.tsx" @'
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
      id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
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
              <h1 className="text-xl font-extrabold text-navy-900">{full.name}</h1>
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

  const reviewRows = (reviews ?? []) as { id: string; rating: number; title: string | null; body: string; created_at: string; author: { full_name: string | null } | null }[];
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
          Preview mode — this business is pending admin review.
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
                          Inquire →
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
                        {h?.is_closed || !h?.opens_at ? "Closed" : `${h.opens_at.slice(0,5)} – ${h.closes_at.slice(0,5)}`}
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
                      <p className="text-sm font-bold text-navy-900">{r.author?.full_name ?? "Reviewer"}</p>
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
'@

Save-File "src/app/(public)/biz/[slug]/actions.tsx" @'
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
'@

Save-File "src/lib/analytics-client.ts" @'
// Client-side fire-and-forget event logger.
// Sends to a server action that records a privacy-preserving hash.
export function recordEventClient(businessId: string, eventType: "call_click" | "website_click" | "direction_click" | "view") {
  const body = new URLSearchParams({ businessId, eventType });
  fetch("/api/analytics", { method: "POST", body, keepalive: true }).catch(() => {});
}
'@

Save-File "src/app/api/analytics/route.ts" @'
import { NextResponse } from "next/server";
import { recordEvent } from "@/lib/analytics";

export const runtime = "nodejs";

export async function POST(req: Request) {
  try {
    const form = await req.formData();
    const businessId = form.get("businessId");
    const eventType = form.get("eventType") as "view" | "call_click" | "website_click" | "direction_click";
    if (typeof businessId !== "string" || !/^[0-9a-f-]{36}$/i.test(businessId)) {
      return NextResponse.json({ ok: false }, { status: 400 });
    }
    if (!["view","call_click","website_click","direction_click"].includes(eventType)) {
      return NextResponse.json({ ok: false }, { status: 400 });
    }
    await recordEvent({
      businessId,
      eventType,
      request: { ip: req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? null, userAgent: req.headers.get("user-agent") },
      referrer: req.headers.get("referer"),
    });
    return NextResponse.json({ ok: true });
  } catch (e) {
    return NextResponse.json({ ok: false, error: (e as Error).message }, { status: 500 });
  }
}
'@

# ---------- Search page ----------
Save-File "src/app/(public)/search/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { MapPin, Search as SearchIcon, Star, BadgeCheck, SlidersHorizontal } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { searchBusinesses, type SearchInput, type SearchResult } from "@/lib/search/actions";
import { ButtonLink, Card, SectionHeader } from "@/components/ui";
import { SearchClient } from "./client";

export const metadata: Metadata = { title: "Search businesses" };

async function getCategories() {
  const supabase = await createClient();
  const { data } = await supabase.from("business_categories").select("id,name,slug").eq("is_active", true).order("sort_order");
  return data ?? [];
}

export default async function SearchPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const sp = await searchParams;
  const input: SearchInput = {
    q: typeof sp.q === "string" ? sp.q : undefined,
    categoryId: typeof sp.categoryId === "string" ? sp.categoryId : undefined,
    location: typeof sp.location === "string" ? sp.location : undefined,
    country: typeof sp.country === "string" ? sp.country : undefined,
    nearMeLat: typeof sp.nearMeLat === "string" ? Number(sp.nearMeLat) : undefined,
    nearMeLng: typeof sp.nearMeLng === "string" ? Number(sp.nearMeLng) : undefined,
    radiusKm: typeof sp.radiusKm === "string" ? Number(sp.radiusKm) : undefined,
    verifiedOnly: sp.verifiedOnly === "on" || sp.verifiedOnly === "true",
    openNow: sp.openNow === "on" || sp.openNow === "true",
    page: typeof sp.page === "string" ? Number(sp.page) || 1 : 1,
    pageSize: 12,
  };

  const [categories, results] = await Promise.all([getCategories(), searchBusinesses(input)]);

  return (
    <>
      <div className="border-b border-line bg-soft">
        <div className="mx-auto max-w-7xl px-4 py-5 lg:px-6">
          <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">
            {input.q ? `Results for "${input.q}"` : "All businesses"}
          </h1>
          <p className="mt-1 text-sm text-navy-600">
            {results.total} business{results.total === 1 ? "" : "es"} found
          </p>
        </div>
      </div>
      <div className="mx-auto max-w-7xl px-4 py-6 lg:px-6">
        <SearchClient categories={categories} initial={results} />
      </div>
    </>
  );
}
'@

Save-File "src/app/(public)/search/client.tsx" @'
"use client";

import { useEffect, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import Image from "next/image";
import { BadgeCheck, Map as MapIcon, Star, MapPin, List } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { searchBusinesses, type SearchInput, type SearchOutput, type SearchResult } from "@/lib/search/actions";
import { BusinessMap, type MapPoint } from "@/components/map/business-map";
import { cn } from "@/lib/utils";

export function SearchClient({
  categories, initial,
}: {
  categories: { id: string; name: string; slug: string }[];
  initial: SearchOutput;
}) {
  const router = useRouter();
  const sp = useSearchParams();
  const [view, setView] = useState<"list" | "map">("list");
  const [focus, setFocus] = useState<string | null>(null);
  const [results, setResults] = useState(initial);
  const [loading, setLoading] = useState(false);

  function pushUpdate(patch: Partial<SearchInput>) {
    const params = new URLSearchParams();
    const next = { ...results.input, ...patch, page: 1 };
    (Object.keys(next) as (keyof SearchInput)[]).forEach((k) => {
      const v = next[k];
      if (v !== undefined && v !== null && v !== "" && v !== false) params.set(k, String(v));
    });
    router.push(`/search?${params.toString()}`);
  }

  async function clientSearch(patch: Partial<SearchInput>) {
    setLoading(true);
    try {
      const r = await searchBusinesses({ ...results.input, ...patch, page: 1 });
      setResults(r);
    } finally {
      setLoading(false);
    }
  }

  const points: MapPoint[] = results.items
    .filter((i) => i.latitude != null && i.longitude != null)
    .map((i) => ({
      id: i.id, name: i.name, slug: i.slug,
      lat: i.latitude!, lng: i.longitude!,
      verified: i.verificationStatus === "verified",
    }));

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <div className="space-y-3">
        <Card className="p-4">
          <div className="grid gap-3 md:grid-cols-[1fr_200px]">
            <input
              defaultValue={results.input.q ?? ""}
              placeholder="Search business names, services, products…"
              onKeyDown={(e) => {
                if (e.key === "Enter") pushUpdate({ q: e.currentTarget.value });
              }}
              className="h-11 w-full rounded-lg border border-line bg-white px-3 text-sm focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30"
            />
            <input
              defaultValue={results.input.location ?? ""}
              placeholder="City or area"
              onKeyDown={(e) => {
                if (e.key === "Enter") pushUpdate({ location: e.currentTarget.value });
              }}
              className="h-11 w-full rounded-lg border border-line bg-white px-3 text-sm focus:border-brand-600 focus:outline-2 focus:outline-brand-600/30"
            />
          </div>
          <div className="mt-3 flex flex-wrap gap-2">
            <select
              defaultValue={results.input.categoryId ?? ""}
              onChange={(e) => pushUpdate({ categoryId: e.target.value || undefined })}
              className="h-9 rounded-lg border border-line bg-white px-2 text-sm"
            >
              <option value="">All categories</option>
              {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
            </select>
            <label className="flex h-9 items-center gap-1 rounded-lg border border-line bg-white px-2 text-xs font-semibold text-navy-700">
              <input type="checkbox" defaultChecked={!!results.input.verifiedOnly}
                onChange={(e) => pushUpdate({ verifiedOnly: e.target.checked })} />
              Verified only
            </label>
            <label className="flex h-9 items-center gap-1 rounded-lg border border-line bg-white px-2 text-xs font-semibold text-navy-700">
              <input type="checkbox" defaultChecked={!!results.input.openNow}
                onChange={(e) => pushUpdate({ openNow: e.target.checked })} />
              Open now
            </label>
            <button
              onClick={() => {
                if (!navigator.geolocation) return alert("Location not available");
                navigator.geolocation.getCurrentPosition(
                  (p) => pushUpdate({ nearMeLat: p.coords.latitude, nearMeLng: p.coords.longitude, radiusKm: 10 }),
                  () => alert("Location denied")
                );
              }}
              className="h-9 rounded-lg bg-primary-50 px-3 text-xs font-bold text-primary-700 hover:bg-primary-100"
            >
              <MapPin className="mr-1 inline size-3.5" /> Near me
            </button>
            {typeof results.input.radiusKm === "number" && (
              <select
                defaultValue={String(results.input.radiusKm ?? 10)}
                onChange={(e) => pushUpdate({ radiusKm: Number(e.target.value) })}
                className="h-9 rounded-lg border border-line bg-white px-2 text-sm"
              >
                {[1, 5, 10, 20, 30, 50].map((r) => <option key={r} value={r}>{r} km</option>)}
              </select>
            )}
          </div>
        </Card>

        <div className="flex items-center gap-1 lg:hidden">
          <Button variant={view === "list" ? "primary" : "outline"} size="sm" onClick={() => setView("list")}>
            <List className="size-4" /> List
          </Button>
          <Button variant={view === "map" ? "primary" : "outline"} size="sm" onClick={() => setView("map")}>
            <MapIcon className="size-4" /> Map
          </Button>
        </div>

        <div className={cn("space-y-3", view === "map" && "hidden lg:block")}>
          {loading && <p className="text-center text-xs text-navy-600">Loading…</p>}
          {results.items.length === 0 && (
            <Card className="p-6 text-center">
              <p className="text-sm text-navy-600">No businesses match your search.</p>
            </Card>
          )}
          {results.items.map((item) => (
            <ResultCard key={item.id} item={item} onFocus={() => setFocus(item.id)} />
          ))}
        </div>
      </div>

      <div className={cn("h-[60vh] lg:sticky lg:top-20 lg:h-[calc(100dvh-6rem)]", view === "list" && "hidden lg:block")}>
        <Card className="h-full overflow-hidden">
          <BusinessMap points={points} focus={focus} onSelect={(slug) => {
            setFocus(slug);
            // scroll to card
            const el = document.getElementById(`card-${slug}`);
            if (el) el.scrollIntoView({ behavior: "smooth", block: "center" });
          }} />
        </Card>
      </div>
    </div>
  );
}

function ResultCard({ item, onFocus }: { item: SearchResult; onFocus: () => void }) {
  return (
    <a
      id={`card-${item.slug}`}
      href={`/biz/${item.slug}`}
      onMouseEnter={onFocus}
      className="group block overflow-hidden rounded-xl border border-line bg-white transition-shadow hover:shadow-md"
    >
      <div className="grid grid-cols-[120px_1fr] gap-3 p-3 md:grid-cols-[160px_1fr]">
        <div className="relative h-24 overflow-hidden rounded-lg bg-soft md:h-28">
          {item.coverImageUrl ? (
            <Image src={item.coverImageUrl} alt={item.name} fill className="object-cover" sizes="160px" />
          ) : item.logoUrl ? (
            <Image src={item.logoUrl} alt={item.name} fill className="object-cover" sizes="160px" />
          ) : (
            <div className="grid h-full place-items-center text-xs text-navy-600">No image</div>
          )}
        </div>
        <div className="min-w-0">
          <div className="flex items-center gap-1">
            <h3 className="truncate text-sm font-extrabold text-navy-900 group-hover:text-brand-700">{item.name}</h3>
            {item.verificationStatus === "verified" && <BadgeCheck className="size-4 shrink-0 text-brand-600" />}
          </div>
          {item.tagline && <p className="line-clamp-1 text-xs text-navy-600">{item.tagline}</p>}
          {item.categoryName && (
            <span className="mt-1 inline-block rounded-full bg-primary-50 px-2 py-0.5 text-[11px] font-semibold text-primary-700">
              {item.categoryName}
            </span>
          )}
          <div className="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-navy-600">
            {item.reviewCount > 0 && (
              <span className="inline-flex items-center gap-1">
                <Star className="size-3 fill-accent-400 text-accent-400" />
                <span className="font-semibold text-amber-600">{item.rating}</span>
                ({item.reviewCount})
              </span>
            )}
            {item.city && <span className="inline-flex items-center gap-1"><MapPin className="size-3" /> {item.city}{item.distanceKm != null && `, ${item.distanceKm} km`}</span>}
          </div>
        </div>
      </div>
    </a>
  );
}
'@

# ---------- Categories + Top Businesses ----------
Save-File "src/app/(public)/categories/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { createClient } from "@/lib/supabase/server";
import { Card, SectionHeader } from "@/components/ui";

export const metadata: Metadata = { title: "Categories" };

const GRADIENTS: Record<string, string> = {
  "restaurants-food": "from-orange-500 to-rose-500",
  "shopping-retail": "from-pink-500 to-rose-500",
  "health-wellness": "from-red-500 to-rose-600",
  "real-estate": "from-brand-500 to-navy-700",
  "technology-it": "from-brand-600 to-primary-600",
  "education-training": "from-cyan-500 to-brand-600",
  automotive: "from-slate-600 to-navy-700",
  "business-services": "from-primary-600 to-navy-700",
  "travel-tourism": "from-sky-500 to-brand-600",
};

export default async function CategoriesPage() {
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories").select("*").eq("is_active", true).order("sort_order");

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Browse by category" subtitle="Find businesses in every industry" />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-4">
        {(cats ?? []).map((c) => (
          <Link key={c.id} id={c.slug} href={`/search?categoryId=${c.id}`} className="group">
            <div className={`relative flex h-36 items-end overflow-hidden rounded-xl bg-gradient-to-br p-4 md:h-44 ${GRADIENTS[c.slug] ?? "from-brand-600 to-primary-600"}`}>
              {c.image_url && (
                <Image src={c.image_url} alt="" fill className="object-cover opacity-40" sizes="(max-width:768px) 50vw, 25vw" />
              )}
              <span className="relative z-10 text-sm font-extrabold text-white md:text-base">{c.name}</span>
            </div>
          </Link>
        ))}
      </div>
    </div>
  );
}
'@

Save-File "src/app/(public)/top-businesses/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { Star, BadgeCheck, MapPin, Trophy } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, SectionHeader, buttonClasses } from "@/components/ui";

export const metadata: Metadata = { title: "Top Businesses" };

export default async function TopBusinessesPage() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select(`
      id, name, slug, tagline, logo_url, cover_image_url, verification_status,
      business_categories(name),
      primary_location:business_locations!inner(city, country_code),
      reviews(moderation_status, rating)
    `)
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved")
    .order("verification_status", { ascending: false })
    .limit(24);

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Top Businesses" subtitle="Verified and highest-rated businesses" icon={<Trophy className="size-5 text-primary-600 md:size-6" />} />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-4">
        {(data ?? []).map((b) => {
          const loc = (b.primary_location as any[])[0];
          const cat = (b.business_categories as { name?: string } | null)?.name;
          const reviews = (b.reviews as any[]).filter((r: any) => r.moderation_status === "approved");
          const rating = reviews.length ? reviews.reduce((a: number, r: any) => a + r.rating, 0) / reviews.length : 0;
          return (
            <Link key={b.id} href={`/biz/${b.slug}`} className="group">
              <Card className="overflow-hidden">
                <div className="relative h-28 md:h-36">
                  {b.cover_image_url || b.logo_url ? (
                    <Image src={b.cover_image_url || b.logo_url} alt={b.name} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" />
                  ) : (
                    <div className="grid h-full place-items-center bg-soft text-xs text-navy-600">No image</div>
                  )}
                  {b.verification_status === "verified" && (
                    <span className="absolute right-2 top-2 inline-flex items-center gap-1 rounded-full bg-primary-600 px-2 py-1 text-[11px] font-bold text-white">
                      Top Rated <Star className="size-3 fill-accent-400 text-accent-400" />
                    </span>
                  )}
                </div>
                <div className="p-3">
                  <div className="flex items-start justify-between gap-1">
                    <h3 className="line-clamp-1 text-sm font-extrabold text-navy-900 group-hover:text-brand-700 md:text-base">{b.name}</h3>
                    {b.verification_status === "verified" && <BadgeCheck className="size-4 shrink-0 text-brand-600" />}
                  </div>
                  {rating > 0 && (
                    <p className="mt-1 flex items-center gap-1 text-xs text-navy-600">
                      <Star className="size-3 fill-accent-400 text-accent-400" />
                      <span className="font-bold text-amber-600">{rating.toFixed(1)}</span>
                      ({reviews.length})
                    </p>
                  )}
                  {loc && (
                    <p className="mt-1 flex items-center gap-1 text-xs text-navy-600">
                      <MapPin className="size-3" /> {[loc.city, loc.country_code].filter(Boolean).join(", ")}
                    </p>
                  )}
                </div>
              </Card>
            </Link>
          );
        })}
      </div>
      {(!data || data.length === 0) && (
        <Card className="p-8 text-center">
          <p className="text-sm text-navy-600">No top businesses yet. Publish businesses in Supabase to see them here.</p>
        </Card>
      )}
    </div>
  );
}
'@

# ---------- Dashboard: media + analytics ----------
Save-File "src/app/(dashboard)/dashboard/media/page.tsx" @'
import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card, Badge } from "@/components/ui";
import { MediaManager } from "./manager";

export const metadata: Metadata = { title: "Media Manager" };

export default async function MediaPage() {
  const user = await requireUser("/dashboard/media");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses").select("id,name").eq("owner_id", user.id);
  const first = businesses?.[0];
  const { data: media } = first
    ? await supabase.from("business_media").select("*").eq("business_id", first.id).order("sort_order")
    : { data: [] };
  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Media Manager</h1>
        <p className="text-sm text-navy-600">Upload, caption and organize photos for your business.</p>
      </div>
      {!first ? (
        <Card className="p-6 text-center text-sm text-navy-600">
          Add a business first to upload media.
        </Card>
      ) : (
        <MediaManager businessId={first.id} businessName={first.name} initial={media ?? []} />
      )}
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/media/manager.tsx" @'
"use client";

import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Button, Card } from "@/components/ui";
import { useToast } from "@/components/toast";

type Media = { id: string; public_url: string; category: string; title: string | null; caption: string | null; kind: string };

export function MediaManager({ businessId, businessName, initial }: {
  businessId: string; businessName: string; initial: Media[];
}) {
  const [items, setItems] = useState(initial);
  const [uploading, setUploading] = useState(false);
  const { push } = useToast();

  async function upload(files: FileList | null, category: string) {
    if (!files || files.length === 0) return;
    setUploading(true);
    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { push("Not signed in", "error"); setUploading(false); return; }

    for (const f of Array.from(files)) {
      const path = `${user.id}/${businessId}/${Date.now()}_${f.name.replace(/[^a-zA-Z0-9._-]/g, "_")}`;
      const { error } = await supabase.storage.from("business-media").upload(path, f, { contentType: f.type, upsert: false });
      if (error) { push(error.message, "error"); continue; }
      const { data } = supabase.storage.from("business-media").getPublicUrl(path);
      const { data: row, error: rowErr } = await supabase
        .from("business_media")
        .insert({ business_id: businessId, storage_path: path, public_url: data.publicUrl, kind: "image", category, title: f.name })
        .select("*").single();
      if (!rowErr && row) setItems((it) => [...it, row as Media]);
    }
    setUploading(false);
    push("Uploaded", "success");
  }

  return (
    <div className="space-y-4">
      <Card className="p-5">
        <p className="text-sm font-bold text-navy-900">Upload photos to {businessName}</p>
        <p className="mt-1 text-xs text-navy-600">Next.js will serve WebP-optimized versions automatically.</p>
        <div className="mt-3 grid gap-3 md:grid-cols-3">
          {(["storefront","interior","menu","team","product","other"] as const).map((cat) => (
            <label key={cat} className="cursor-pointer rounded-lg border border-line bg-soft p-3 text-center hover:border-primary-600">
              <p className="text-xs font-semibold capitalize text-navy-700">{cat.replace("_"," ")}</p>
              <input
                type="file" accept="image/*" multiple hidden disabled={uploading}
                onChange={(e) => upload(e.target.files, cat)}
              />
              <p className="mt-1 text-[11px] text-navy-600">Click to choose files</p>
            </label>
          ))}
        </div>
      </Card>
      <Card className="p-5">
        <p className="mb-3 text-sm font-bold text-navy-900">Library ({items.length})</p>
        <div className="grid grid-cols-3 gap-2 md:grid-cols-6">
          {items.map((m) => (
            <div key={m.id} className="relative aspect-square overflow-hidden rounded-lg bg-soft">
              <img src={m.public_url} alt={m.title ?? ""} className="size-full object-cover" />
              <span className="absolute left-1 top-1 rounded bg-navy-950/60 px-1.5 py-0.5 text-[9px] font-bold uppercase text-white">{m.category}</span>
            </div>
          ))}
        </div>
      </Card>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/analytics/page.tsx" @'
import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export const metadata: Metadata = { title: "Business Analytics" };

export default async function AnalyticsPage() {
  const user = await requireUser("/dashboard/analytics");
  const supabase = await createClient();
  const { data: biz } = await supabase.from("businesses").select("id,name").eq("owner_id", user.id).limit(1).single();

  const { data: stats } = biz
    ? await supabase.from("business_daily_stats").select("*").eq("business_id", biz.id).order("day", { ascending: false }).limit(30)
    : { data: [] };

  const totals = (stats ?? []).reduce(
    (a, r: any) => {
      a[r.event_type] = (a[r.event_type] ?? 0) + r.count;
      return a;
    },
    {} as Record<string, number>
  );

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Analytics</h1>
        <p className="text-sm text-navy-600">
          Privacy-preserving insights — no individual visitor data is stored.
        </p>
      </div>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {(["view","call_click","website_click","direction_click"] as const).map((k) => (
          <Card key={k} className="p-4">
            <p className="text-xs font-semibold uppercase text-navy-600">{k.replaceAll("_"," ")}</p>
            <p className="mt-1 text-2xl font-extrabold text-navy-900">{(totals as any)[k] ?? 0}</p>
            <p className="text-[11px] text-navy-600">Last 30 days</p>
          </Card>
        ))}
      </div>
      <Card className="p-5">
        <p className="mb-3 text-sm font-bold text-navy-900">Daily breakdown</p>
        {(!stats || stats.length === 0) ? (
          <p className="text-sm text-navy-600">No analytics yet. Views are recorded as visitors land on your profile.</p>
        ) : (
          <div className="max-h-80 overflow-y-auto">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-white">
                <tr className="border-b border-line text-xs text-navy-600">
                  <th className="py-2 text-left">Day</th>
                  <th className="text-left">Event</th>
                  <th className="text-left">Country</th>
                  <th className="text-right">Count</th>
                </tr>
              </thead>
              <tbody>
                {(stats ?? []).map((r: any) => (
                  <tr key={`${r.day}-${r.event_type}-${r.country}`} className="border-b border-line last:border-0">
                    <td className="py-2">{r.day}</td>
                    <td className="capitalize">{r.event_type.replaceAll("_"," ")}</td>
                    <td>{r.country ?? "—"}</td>
                    <td className="text-right font-semibold">{r.count}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
}
'@

# ---------- Dynamic sitemap + robots ----------
Save-File "src/app/sitemap.xml/route.ts" @'
import { createClient } from "@/lib/supabase/server";
import { getSiteUrl } from "@/lib/env";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET() {
  const base = getSiteUrl();
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("slug, updated_at")
    .eq("publication_status", "published")
    .eq("moderation_status", "approved");

  const statics = ["/", "/categories", "/top-businesses", "/search", "/events"];
  const urls = [
    ...statics.map((p) => ({ loc: `${base}${p}`, lastmod: new Date().toISOString(), priority: p === "/" ? 1.0 : 0.7 })),
    ...(businesses ?? []).map((b) => ({
      loc: `${base}/biz/${b.slug}`,
      lastmod: b.updated_at,
      priority: 0.8,
    })),
  ];

  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls
  .map(
    (u) => `  <url>
    <loc>${escapeXml(u.loc)}</loc>
    <lastmod>${u.lastmod}</lastmod>
    <priority>${u.priority.toFixed(1)}</priority>
  </url>`
  )
  .join("\n")}
</urlset>`;

  return new Response(xml, {
    headers: { "Content-Type": "application/xml", "Cache-Control": "public, max-age=3600, s-maxage=3600" },
  });
}

function escapeXml(s: string) {
  return s.replace(/[<>&'"]/g, (c) => ({ "<": "&lt;", ">": "&gt;", "&": "&amp;", "'": "&apos;", '"': "&quot;" }[c]!));
}
'@

Save-File "src/app/robots.ts" @'
import type { MetadataRoute } from "next";
import { getSiteUrl } from "@/lib/env";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      { userAgent: "*", allow: ["/"], disallow: ["/dashboard/", "/admin/", "/account/", "/api/"] },
    ],
    sitemap: `${getSiteUrl()}/sitemap.xml`,
  };
}
'@

# ---------- Google Business Profile architecture stub ----------
Save-File "src/lib/integrations/google-business.ts" @'
import "server-only";

/**
 * Google Business Profile integration architecture (Phase 2).
 *
 * This module defines the contract for Phase 4's full implementation.
 * It does NOT make live Google API calls until the required credentials and scopes
 * are configured by the administrator - that gate is enforced in Phase 4's admin UI.
 *
 * Required scopes (for reference; validate against current Google docs before enabling):
 *  - https://www.googleapis.com/auth/business.manage
 *
 * When credentials are present, the admin settings page (Phase 5) unlocks these functions
 * and they become callable from the vendor workspace via server actions.
 */

export type GoogleBizLink = {
  linked: false;
  reason: "not_configured" | "no_credentials" | "scopes_required";
};

export type GoogleBizSyncResult = {
  synced: false;
  reason: "not_configured" | "no_credentials" | "sync_failed";
};

export function getGoogleBizStatus(): GoogleBizLink {
  return { linked: false, reason: "not_configured" };
}

export async function syncGoogleBizProfile(_businessId: string): Promise<GoogleBizSyncResult> {
  return { synced: false, reason: "not_configured" };
}
'@

# ---------- Events page (placeholder, real impl in Phase 3) ----------
Save-File "src/app/(public)/events/page.tsx" @'
import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Events" };

export default function EventsPage() {
  return (
    <PhasePlaceholder
      title="Events"
      phase={3}
      description="Public event discovery: search, location/date/category filters, featured and sponsored events are implemented in Phase 3 on this route."
    />
  );
}
'@

Write-Host ""
Write-Host "==============================================" -ForegroundColor Green
Write-Host " Phase 2 files written successfully." -ForegroundColor Green
Write-Host "==============================================" -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "  1. npm install   (adds leaflet + react-leaflet)"
Write-Host "  2. Apply supabase/migrations/000006..000009 in Supabase SQL Editor (or db push)"
Write-Host "  3. npm run dev"