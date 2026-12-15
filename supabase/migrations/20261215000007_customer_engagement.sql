create table public.saved_businesses (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  saved_at timestamptz not null default now(),
  primary key (user_id, business_id)
);
create table public.business_follows (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  followed_at timestamptz not null default now(),
  primary key (user_id, business_id)
);
create type public.review_moderation_status as enum ('pending_review','approved','rejected','hidden');
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  title text, body text not null,
  moderation_status public.review_moderation_status not null default 'pending_review',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger reviews_updated_at before update on public.reviews
  for each row execute function public.set_updated_at();
create index reviews_business_idx on public.reviews(business_id, created_at desc);
create table public.profile_views (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  visitor_hash text, country text, state_region text, city text, referrer text,
  event_type text not null check (event_type in ('view','call_click','website_click','direction_click')),
  created_at timestamptz not null default now()
);
create index profile_views_business_idx on public.profile_views(business_id, created_at desc);
create or replace view public.business_daily_stats as
select business_id, (created_at at time zone 'UTC')::date as day, event_type, country, count(*)::int as count
from public.profile_views
where public.owns_business(business_id) or public.is_admin()
group by 1,2,3,4;
grant select on public.business_daily_stats to authenticated;
alter table public.saved_businesses enable row level security;
alter table public.business_follows enable row level security;
alter table public.reviews enable row level security;
alter table public.profile_views enable row level security;
create policy "saved_own" on public.saved_businesses for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "follows_own" on public.business_follows for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "reviews_public_read" on public.reviews for select to anon, authenticated using (moderation_status = 'approved');
create policy "reviews_insert_own" on public.reviews for insert to authenticated with check (
  author_id = auth.uid() and exists (select 1 from public.businesses b where b.id = business_id and b.publication_status = 'published' and b.moderation_status = 'approved'));
create policy "reviews_update_own" on public.reviews for update to authenticated using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy "reviews_delete_own_or_admin" on public.reviews for delete to authenticated using (author_id = auth.uid() or public.is_admin());
create policy "views_insert" on public.profile_views for insert to anon, authenticated with check (true);