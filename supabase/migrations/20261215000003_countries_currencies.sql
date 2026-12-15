-- Phase 1: country/currency foundation (Phase 4 pricing + gateways build on this)
create type public.payment_gateway as enum ('paystack','flutterwave','stripe','paypal');

create table public.currencies (
  code text primary key,
  name text not null,
  symbol text not null,
  decimals int not null default 2
);

create table public.countries (
  code text primary key check (code ~ '^[A-Z]{2}$'),
  name text not null,
  currency_code text not null references public.currencies(code),
  phone_code text,
  business_plans_enabled boolean not null default true,
  events_enabled boolean not null default true,
  event_promotion_enabled boolean not null default true,
  advertising_enabled boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger countries_updated_at before update on public.countries
  for each row execute function public.set_updated_at();

create table public.country_payment_gateways (
  country_code text not null references public.countries(code) on delete cascade,
  gateway public.payment_gateway not null,
  is_enabled boolean not null default false,
  priority int not null default 1,
  config_status text not null default 'not_configured'
    check (config_status in ('not_configured','configured','tested','error')),
  primary key (country_code, gateway)
);

insert into public.currencies (code, name, symbol, decimals) values
  ('NGN','Nigerian Naira','â‚¦',2), ('GHS','Ghanaian Cedi','â‚µ',2),
  ('GBP','British Pound','Â£',2), ('USD','US Dollar','$',2), ('EUR','Euro','â‚¬',2);

insert into public.countries (code, name, currency_code, phone_code) values
  ('NG','Nigeria','NGN','+234'), ('GH','Ghana','GHS','+233'),
  ('GB','United Kingdom','GBP','+44'), ('US','United States','USD','+1');

insert into public.country_payment_gateways (country_code, gateway, is_enabled, priority) values
  ('NG','paystack',true,1), ('NG','flutterwave',true,2),
  ('GH','paystack',true,1), ('GH','flutterwave',true,2),
  ('GB','stripe',true,1), ('GB','paypal',true,2),
  ('US','stripe',true,1), ('US','paypal',true,2);

alter table public.currencies enable row level security;
alter table public.countries enable row level security;
alter table public.country_payment_gateways enable row level security;

create policy "currencies_public_read" on public.currencies for select to anon, authenticated using (true);
create policy "countries_public_read" on public.countries for select to anon, authenticated using (true);
create policy "gateways_admin_read" on public.country_payment_gateways for select to authenticated using (public.is_admin());

create policy "currencies_admin_write" on public.currencies for all to authenticated
  using (public.has_permission('settings.manage')) with check (public.has_permission('settings.manage'));
create policy "countries_admin_write" on public.countries for all to authenticated
  using (public.has_permission('settings.manage')) with check (public.has_permission('settings.manage'));
create policy "gateways_admin_write" on public.country_payment_gateways for all to authenticated
  using (public.has_permission('payments.manage')) with check (public.has_permission('payments.manage'));