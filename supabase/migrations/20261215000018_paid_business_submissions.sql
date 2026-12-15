-- Paid business listing submissions, country-specific prices and supported Flutterwave collection currencies.

insert into public.currencies (code, name, symbol, decimals) values
  ('XAF','Central African CFA Franc','FCFA',0),
  ('XOF','West African CFA Franc','CFA',0),
  ('ZAR','South African Rand','R',2),
  ('MWK','Malawian Kwacha','MK',2),
  ('KES','Kenyan Shilling','KSh',2),
  ('UGX','Ugandan Shilling','USh',0),
  ('RWF','Rwandan Franc','FRw',0),
  ('TZS','Tanzanian Shilling','TSh',2),
  ('EGP','Egyptian Pound','E£',2)
on conflict (code) do update set name = excluded.name, symbol = excluded.symbol, decimals = excluded.decimals;

insert into public.countries (code, name, currency_code, phone_code) values
  ('CM','Cameroon','XAF','+237'),
  ('CI','Cote d''Ivoire','XOF','+225'),
  ('SN','Senegal','XOF','+221'),
  ('ZA','South Africa','ZAR','+27'),
  ('MW','Malawi','MWK','+265'),
  ('KE','Kenya','KES','+254'),
  ('UG','Uganda','UGX','+256'),
  ('RW','Rwanda','RWF','+250'),
  ('TZ','Tanzania','TZS','+255'),
  ('EG','Egypt','EGP','+20')
on conflict (code) do update set
  name = excluded.name,
  currency_code = excluded.currency_code,
  phone_code = excluded.phone_code,
  is_active = true;

-- This is a deliberately narrow allow-list: only currencies documented for the respective
-- Flutterwave collection regions are offered in the listing-fee currency selector.
create table if not exists public.flutterwave_country_currencies (
  country_code text not null references public.countries(code) on delete cascade,
  currency_code text not null references public.currencies(code),
  created_at timestamptz not null default now(),
  primary key (country_code, currency_code)
);

insert into public.flutterwave_country_currencies (country_code, currency_code) values
  ('NG','NGN'), ('US','USD'), ('GB','GBP'), ('GH','GHS'),
  ('CM','XAF'), ('CI','XOF'), ('SN','XOF'), ('ZA','ZAR'),
  ('MW','MWK'), ('KE','KES'), ('UG','UGX'), ('RW','RWF'),
  ('TZ','TZS'), ('EG','EGP')
on conflict do nothing;

create table if not exists public.listing_fee_prices (
  id uuid primary key default gen_random_uuid(),
  country_code text not null unique references public.countries(code) on delete cascade,
  currency_code text not null references public.currencies(code),
  amount numeric(12,2) not null check (amount > 0),
  is_active boolean not null default true,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint listing_fee_country_currency_supported
    foreign key (country_code, currency_code)
    references public.flutterwave_country_currencies(country_code, currency_code)
);

create index if not exists listing_fee_prices_active_idx
  on public.listing_fee_prices(is_active, country_code);

alter table public.businesses
  add column if not exists rejection_reason text,
  add column if not exists submitted_at timestamptz;

alter table public.flutterwave_country_currencies enable row level security;
alter table public.listing_fee_prices enable row level security;

drop policy if exists "flutterwave_country_currencies_public_read" on public.flutterwave_country_currencies;
create policy "flutterwave_country_currencies_public_read"
  on public.flutterwave_country_currencies for select to anon, authenticated using (true);

drop policy if exists "listing_fee_prices_public_read" on public.listing_fee_prices;
create policy "listing_fee_prices_public_read"
  on public.listing_fee_prices for select to anon, authenticated using (is_active or public.is_admin());

drop policy if exists "listing_fee_prices_admin_manage" on public.listing_fee_prices;
create policy "listing_fee_prices_admin_manage"
  on public.listing_fee_prices for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop trigger if exists listing_fee_prices_updated_at on public.listing_fee_prices;
create trigger listing_fee_prices_updated_at
  before update on public.listing_fee_prices
  for each row execute function public.set_updated_at();
