-- Phase 3: the 5 commercial plans. Plans are DATA, not code, so Phase 5 admin can
-- change prices, durations, location capacity and entitlements without a migration.
create type public.plan_tier as enum ('basic','verified','featured','growth','scaling');

create table public.business_plans (
  id uuid primary key default gen_random_uuid(),
  tier public.plan_tier not null,
  country_code text not null references public.countries(code),
  currency_code text not null references public.currencies(code),
  name text not null,
  description text,
  price_amount numeric(12,2) not null,
  duration_days int not null,
  location_capacity int not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger business_plans_updated_at before update on public.business_plans
  for each row execute function public.set_updated_at();
create index business_plans_tier_country_idx on public.business_plans(tier, country_code);

create table public.plan_entitlements (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.business_plans(id) on delete cascade,
  key text not null,
  value jsonb not null default 'true'::jsonb,
  unique (plan_id, key)
);

-- Seed the 5 Nigerian plans (spec A).
insert into public.business_plans (tier, country_code, currency_code, name, description, price_amount, duration_days, location_capacity) values
  ('basic',    'NG','NGN','Basic Listing','Public listing with standard map pin and basic business information.',1000,0,1),
  ('verified', 'NG','NGN','Verified','Verification process, verified badge, enhanced profile, SEO and management tools. Covers up to 3 selected locations.',7000,365,3),
  ('featured', 'NG','NGN','Featured','Featured visibility, priority placement, highlighted map markers, competitor-ad exclusion on own profile. Applies to selected verified locations.',35000,365,3),
  ('growth',   'NG','NGN','Growth','Advanced analytics, promotional tools, search visibility analytics, priority support.',75000,365,3),
  ('scaling',  'NG','NGN','Scaling','Multiple locations, branch management, centralized analytics, enterprise support.',150000,365,10);

-- Entitlements per tier (configurable - admin can add more in Phase 5).
-- Using a CTE with explicit jsonb casting to avoid VALUES type inference issues.
with entitlement_rows (tier, key) as (
  values
    ('basic'::public.plan_tier, 'public_listing'),
    ('basic'::public.plan_tier, 'standard_map_pin'),
    ('basic'::public.plan_tier, 'basic_profile'),
    ('verified'::public.plan_tier, 'verification_process'),
    ('verified'::public.plan_tier, 'verified_badge'),
    ('verified'::public.plan_tier, 'enhanced_profile'),
    ('verified'::public.plan_tier, 'seo_enhancements'),
    ('featured'::public.plan_tier, 'featured_visibility'),
    ('featured'::public.plan_tier, 'priority_placement'),
    ('featured'::public.plan_tier, 'highlighted_map_markers'),
    ('featured'::public.plan_tier, 'ad_free_profile'),
    ('growth'::public.plan_tier, 'advanced_analytics'),
    ('growth'::public.plan_tier, 'promotional_tools'),
    ('growth'::public.plan_tier, 'search_visibility_analytics'),
    ('growth'::public.plan_tier, 'priority_support'),
    ('scaling'::public.plan_tier, 'branch_management'),
    ('scaling'::public.plan_tier, 'centralized_analytics'),
    ('scaling'::public.plan_tier, 'location_specific_seo')
)
insert into public.plan_entitlements (plan_id, key, value)
select p.id, e.key, 'true'::jsonb
from public.business_plans p
join entitlement_rows e on e.tier = p.tier
where p.country_code = 'NG';

alter table public.business_plans enable row level security;
alter table public.plan_entitlements enable row level security;

create policy "plans_public_read" on public.business_plans for select to anon, authenticated using (is_active or public.has_permission('pricing.manage'));
create policy "plans_admin_write" on public.business_plans for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));
create policy "entitlements_public_read" on public.plan_entitlements for select to anon, authenticated using (true);
create policy "entitlements_admin_write" on public.plan_entitlements for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));