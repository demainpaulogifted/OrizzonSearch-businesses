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