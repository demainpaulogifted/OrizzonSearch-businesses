-- Phase 4: Payment infrastructure
create table payment_gateways (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (provider in ('paystack','flutterwave','stripe','paypal')),
  country_code text not null,
  is_enabled boolean default false,
  created_at timestamptz default now()
);

create table payment_credentials (
  id uuid primary key default gen_random_uuid(),
  gateway_id uuid references payment_gateways(id) on delete cascade,
  credential_type text not null check (credential_type in ('public_key','secret_key','webhook_secret')),
  encrypted_value text not null,
  created_at timestamptz default now(),
  unique(gateway_id, credential_type)
);

create table transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  business_id uuid references businesses(id) on delete cascade,
  business_location_id uuid references business_locations(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  transaction_type text not null check (transaction_type in ('listing_fee','subscription','upgrade','promotion','featured_event','advertising')),
  related_id uuid, -- plan_id, promotion_id, campaign_id, etc.
  gateway_id uuid references payment_gateways(id),
  gateway_transaction_id text,
  amount numeric(12,2) not null,
  currency text not null,
  payment_status text not null default 'pending' check (payment_status in ('pending','successful','failed','refunded')),
  metadata jsonb,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table webhook_logs (
  id uuid primary key default gen_random_uuid(),
  gateway_id uuid references payment_gateways(id),
  event_type text not null,
  payload jsonb,
  signature_valid boolean,
  processed boolean default false,
  received_at timestamptz default now()
);

-- RLS
alter table payment_gateways enable row level security;
alter table payment_credentials enable row level security;
alter table transactions enable row level security;
alter table webhook_logs enable row level security;

create policy "Admin can manage gateways" on payment_gateways for all using (is_admin());
create policy "Users can view enabled gateways" on payment_gateways for select using (is_enabled);

create policy "Admin can manage credentials" on payment_credentials for all using (is_admin());
create policy "Users cannot view credentials" on payment_credentials for select using (false);

create policy "Users can view own transactions" on transactions for select using (user_id = auth.uid() or is_admin());
create policy "Users can create own transactions" on transactions for insert with check (user_id = auth.uid());
create policy "Admin can manage all transactions" on transactions for all using (is_admin());

create policy "Admin can view webhook logs" on webhook_logs for all using (is_admin());

-- Indexes
create index transactions_user_status_idx on transactions(user_id, payment_status);
create index transactions_business_idx on transactions(business_id, payment_status);
create index transactions_gateway_txn_idx on transactions(gateway_id, gateway_transaction_id);