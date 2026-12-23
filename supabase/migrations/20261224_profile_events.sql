create table if not exists public.profile_events (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  event_type text not null,
  country text, region text, city text, referrer text,
  created_at timestamptz not null default now()
);
create index if not exists profile_events_business_idx on public.profile_events(business_id);
create index if not exists profile_events_created_idx on public.profile_events(created_at);
alter table public.profile_events enable row level security;
drop policy if exists "profile_events_owner_select" on public.profile_events;
create policy "profile_events_owner_select" on public.profile_events
  for select to authenticated
  using (business_id in (select id from public.businesses where owner_id = auth.uid()));