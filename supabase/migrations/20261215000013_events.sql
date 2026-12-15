-- Phase 3: events ecosystem.
-- Every event requires ONE approved host business location (enforced by FK + RLS).
-- Moderation_status is INDEPENDENT of the host business's moderation status.

create table public.event_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  icon text,
  sort_order int not null default 0,
  is_active boolean not null default true
);

insert into public.event_categories (name, slug, sort_order) values
  ('Conference','conference',1),('Concert','concert',2),('Festival','festival',3),
  ('Business Event','business-event',4),('Seminar','seminar',5),('Workshop','workshop',6),
  ('Exhibition','exhibition',7),('Networking','networking',8),('Sports','sports',9),
  ('Community','community',10),('Religious','religious',11),('Entertainment','entertainment',12);

create type public.event_moderation_status as enum ('pending_review','approved','rejected','removed');
create type public.promotion_status as enum ('draft','pending_payment','scheduled','active','paused','expired','ended');

create table public.events (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  organizer_id uuid not null references public.profiles(id),
  host_business_location_id uuid not null references public.business_locations(id),
  category_id uuid not null references public.event_categories(id),
  name text not null,
  description text,
  image_url text,
  video_url text,
  venue_name text,
  address_line1 text,
  city text,
  state_region text,
  country_code text references public.countries(code),
  latitude double precision,
  longitude double precision,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  ticket_url text,
  registration_url text,
  organizer_name text,
  organizer_contact text,
  is_featured boolean not null default false,
  moderation_status public.event_moderation_status not null default 'pending_review',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger events_updated_at before update on public.events
  for each row execute function public.set_updated_at();
create index events_slug_idx on public.events(slug);
create index events_dates_idx on public.events(starts_at, ends_at);
create index events_host_idx on public.events(host_business_location_id);
create index events_public_idx on public.events(moderation_status, starts_at desc);

-- Event promotion campaigns. Backend MUST calculate price (never trust browser amount).
-- Campaign stops at LEAST(promotion_end, event_end).
create table public.event_promotions (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  organizer_id uuid not null references public.profiles(id),
  objective text,
  placement text,
  target_country text,
  target_state text,
  target_city text,
  target_audience jsonb,
  currency_code text references public.currencies(code),
  calculated_amount numeric(12,2) not null,
  amount_paid numeric(12,2) not null default 0,
  estimated_impressions int,
  promotion_start timestamptz not null,
  promotion_end timestamptz not null,
  status public.promotion_status not null default 'draft',
  payment_status public.payment_status not null default 'unpaid',
  external_transaction_id text,
  impressions int not null default 0,
  clicks int not null default 0,
  registrations int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger event_promotions_updated_at before update on public.event_promotions
  for each row execute function public.set_updated_at();
create index promos_event_idx on public.event_promotions(event_id);
create index promos_status_idx on public.event_promotions(status, promotion_end);

alter table public.event_categories enable row level security;
alter table public.events enable row level security;
alter table public.event_promotions enable row level security;

create policy "event_cats_public_read" on public.event_categories
  for select to anon, authenticated using (is_active or public.has_permission('categories.manage'));
create policy "event_cats_admin_write" on public.event_categories for all to authenticated
  using (public.has_permission('categories.manage')) with check (public.has_permission('categories.manage'));

-- Public events: approved and within date window (or past events for archive)
create policy "events_public_read" on public.events
  for select to anon, authenticated
  using (
    moderation_status = 'approved'
    or (organizer_id = auth.uid())
    or public.is_admin()
  );
create policy "events_insert_own" on public.events
  for insert to authenticated
  with check (
    organizer_id = auth.uid()
    and exists (
      select 1 from public.business_locations bl
      join public.businesses b on b.id = bl.business_id
      where bl.id = host_business_location_id
        and b.owner_id = auth.uid()
        and bl.moderation_status = 'approved'
        and b.moderation_status = 'approved'
    )
  );
create policy "events_update_own" on public.events
  for update to authenticated
  using (organizer_id = auth.uid() or public.is_admin())
  with check (organizer_id = auth.uid() or public.is_admin());

create policy "promos_organizer_or_admin" on public.event_promotions
  for all to authenticated
  using (organizer_id = auth.uid() or public.is_admin())
  with check (organizer_id = auth.uid() or public.is_admin());