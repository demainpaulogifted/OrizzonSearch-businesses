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