-- Phase 3: subscriptions track paid commercial entitlements.
-- Status separation is preserved: subscription_status is INDEPENDENT of
-- moderation_status, verification_status and publication_status.
create type public.subscription_status as enum (
  'pending_payment','active','trial','past_due','cancelled','expired','suspended'
);
create type public.payment_status as enum ('unpaid','pending','paid','failed','refunded');

create table public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  plan_id uuid not null references public.business_plans(id),
  country_code text not null references public.countries(code),
  currency_code text not null references public.currencies(code),
  amount_paid numeric(12,2) not null,
  amount_snapshot numeric(12,2) not null,   -- frozen at time of purchase
  payment_status public.payment_status not null default 'unpaid',
  status public.subscription_status not null default 'pending_payment',
  gateway text,                              -- populated in Phase 4
  external_transaction_id text,
  starts_at timestamptz,
  renews_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger subscriptions_updated_at before update on public.subscriptions
  for each row execute function public.set_updated_at();
create index subscriptions_owner_idx on public.subscriptions(owner_id);
create index subscriptions_status_idx on public.subscriptions(status, expires_at);

-- Locked locations per subscription. The 3 chosen locations for Verified/Featured/Growth
-- are written here ONCE and never auto-rotated. Upgrades carry forward via this table.
create table public.subscription_locations (
  id uuid primary key default gen_random_uuid(),
  subscription_id uuid not null references public.subscriptions(id) on delete cascade,
  business_location_id uuid not null references public.business_locations(id) on delete cascade,
  carried_from_id uuid references public.subscriptions(id),  -- set when upgrading from a previous sub
  selected_at timestamptz not null default now(),
  unique (subscription_id, business_location_id)
);
create index subloc_sub_idx on public.subscription_locations(subscription_id);

-- History: when a subscription expires we preserve the record (no hard delete).
create table public.subscription_history (
  id uuid primary key default gen_random_uuid(),
  subscription_id uuid not null references public.subscriptions(id) on delete cascade,
  previous_status public.subscription_status not null,
  new_status public.subscription_status not null,
  reason text,
  changed_at timestamptz not null default now()
);

-- Renewal reminders (30 / 14 / 7 / 1 day windows)
create table public.renewal_notifications (
  id uuid primary key default gen_random_uuid(),
  subscription_id uuid not null references public.subscriptions(id) on delete cascade,
  window_days int not null check (window_days in (30,14,7,1)),
  sent_at timestamptz not null default now(),
  unique (subscription_id, window_days)
);

-- Owner RLS (only the owner or admin can see their own subscriptions)
alter table public.subscriptions enable row level security;
alter table public.subscription_locations enable row level security;
alter table public.subscription_history enable row level security;
alter table public.renewal_notifications enable row level security;

create policy "sub_owner_or_admin" on public.subscriptions
  for all to authenticated
  using (owner_id = auth.uid() or public.is_admin())
  with check (owner_id = auth.uid() or public.is_admin());

create policy "subloc_owner_or_admin" on public.subscription_locations
  for all to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id
    and (s.owner_id = auth.uid() or public.is_admin())))
  with check (exists (select 1 from public.subscriptions s where s.id = subscription_id
    and (s.owner_id = auth.uid() or public.is_admin())));

create policy "subhist_owner_or_admin" on public.subscription_history
  for select to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id
    and (s.owner_id = auth.uid() or public.is_admin())));

create policy "renewal_owner_or_admin" on public.renewal_notifications
  for all to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id
    and (s.owner_id = auth.uid() or public.is_admin())))
  with check (exists (select 1 from public.subscriptions s where s.id = subscription_id
    and (s.owner_id = auth.uid() or public.is_admin())));

-- Helper: which plan currently covers a location?
create or replace function public.location_active_subscription(loc_id uuid)
returns uuid language sql stable security invoker set search_path = '' as $$
  select sl.subscription_id from public.subscription_locations sl
  join public.subscriptions s on s.id = sl.subscription_id
  where sl.business_location_id = loc_id
    and s.status in ('active','trial')
    and (s.expires_at is null or s.expires_at > now())
  order by s.created_at desc limit 1
$$;

-- Helper: does the location have any entitlement key?
create or replace function public.location_has_entitlement(loc_id uuid, entitlement_key text)
returns boolean language sql stable security invoker set search_path = '' as $$
  select exists (
    select 1 from public.subscription_locations sl
    join public.subscriptions s on s.id = sl.subscription_id
    join public.business_plans p on p.id = s.plan_id
    join public.plan_entitlements pe on pe.plan_id = p.id
    where sl.business_location_id = loc_id
      and s.status in ('active','trial')
      and (s.expires_at is null or s.expires_at > now())
      and pe.key = entitlement_key
  )
$$;

grant execute on function public.location_active_subscription(uuid) to authenticated;
grant execute on function public.location_has_entitlement(uuid,text) to authenticated;