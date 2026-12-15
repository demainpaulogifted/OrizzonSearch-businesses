-- Phase 4: Discounts and price history
create table price_history (
  id uuid primary key default gen_random_uuid(),
  priceable_type text not null check (priceable_type in ('plan','promotion','ad_placement')),
  priceable_id uuid not null,
  price numeric(12,2) not null,
  currency text not null,
  effective_from timestamptz not null,
  effective_to timestamptz,
  created_at timestamptz default now(),
  unique(priceable_type, priceable_id, effective_from)
);

create table discounts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text unique,
  discount_type text not null check (discount_type in ('percentage','fixed')),
  discount_value numeric(12,2) not null,
  country_code text,
  currency text,
  eligible_product text check (eligible_product in ('plan','promotion','advertising','all')),
  start_date timestamptz not null,
  end_date timestamptz not null,
  usage_limit integer,
  used_count integer default 0,
  is_active boolean default true,
  created_at timestamptz default now()
);

create table discount_usage (
  id uuid primary key default gen_random_uuid(),
  discount_id uuid references discounts(id) on delete cascade,
  transaction_id uuid references transactions(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  used_at timestamptz default now()
);

-- RLS
alter table price_history enable row level security;
alter table discounts enable row level security;
alter table discount_usage enable row level security;

create policy "Users can view price history" on price_history for select using (true);
create policy "Admin can manage price history" on price_history for all using (is_admin());

create policy "Users can view active discounts" on discounts for select using (is_active and start_date <= now() and end_date >= now());
create policy "Admin can manage discounts" on discounts for all using (is_admin());

create policy "Users can view own discount usage" on discount_usage for select using (user_id = auth.uid() or is_admin());
create policy "Users can create own discount usage" on discount_usage for insert with check (user_id = auth.uid());

-- Indexes
create index price_history_type_id_idx on price_history(priceable_type, priceable_id, effective_from);
create index discounts_code_idx on discounts(code) where code is not null;
create index discounts_active_dates_idx on discounts(is_active, start_date, end_date);