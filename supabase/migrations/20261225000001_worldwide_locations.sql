-- Worldwide location infrastructure. Extends existing tables; no breaking changes.

-- 1) Fix mojibake currency symbols from the original seed
update public.currencies set symbol = 'â‚¦' where code = 'NGN';
update public.currencies set symbol = 'â‚µ' where code = 'GHS';
update public.currencies set symbol = 'Â£' where code = 'GBP';
update public.currencies set symbol = 'â‚¬' where code = 'EUR';

-- 2) Country centroids (used to bias address search toward the selected country)
alter table public.countries
  add column if not exists center_lat double precision,
  add column if not exists center_lng double precision;

-- 3) Location metadata on every branch
alter table public.business_locations
  add column if not exists district text,
  add column if not exists formatted_address text,
  add column if not exists place_id text,
  add column if not exists location_source text not null default 'manual',
  add column if not exists location_accuracy text,
  add column if not exists location_verified_at timestamptz;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_source_chk
    check (location_source in ('manual','osm','google','device','import'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_accuracy_chk
    check (location_accuracy is null or location_accuracy in
      ('rooftop','building','street','locality','approximate'));
exception when duplicate_object then null; end $$;

-- 4) Coordinates must come in pairs. Clean legacy half-pairs first.
update public.business_locations set longitude = null where latitude is null and longitude is not null;
update public.business_locations set latitude  = null where longitude is null and latitude is not null;

do $$ begin
  alter table public.business_locations
    add constraint business_locations_coords_pair
    check ((latitude is null) = (longitude is null));
exception when duplicate_object then null; end $$;

-- 5) Lookup indexes
create index if not exists business_locations_region_idx
  on public.business_locations(country_code, state_region, city);
create index if not exists business_locations_coords_idx
  on public.business_locations(latitude, longitude) where latitude is not null;
create index if not exists business_locations_place_idx
  on public.business_locations(place_id) where place_id is not null;

-- 6) Which countries can complete a paid listing right now.
--    View runs with owner rights: it exposes only public flags, never fee/gateway config.
create or replace view public.country_listing_status as
select
  c.code, c.name, c.phone_code, c.center_lat, c.center_lng,
  (
    c.business_plans_enabled and exists (
      select 1
      from public.listing_fee_prices f
      where f.country_code = c.code
        and f.is_active and f.amount > 0
        and exists (select 1 from public.flutterwave_country_currencies fc
                    where fc.country_code = c.code and fc.currency_code = f.currency_code)
        and exists (select 1 from public.payment_gateways g
                    where g.provider = 'flutterwave' and g.country_code = c.code and g.is_enabled)
    )
  ) as listings_enabled
from public.countries c
where c.is_active;

grant select on public.country_listing_status to anon, authenticated;