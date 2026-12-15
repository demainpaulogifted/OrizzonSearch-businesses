$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $root $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "created $rel"
}

# ---------- Migration: business plans + configurable entitlements ----------
Save-File "supabase/migrations/20261215000011_plans_entitlements.sql" @'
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
  location_capacity int not null,   -- how many locations this plan covers at once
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
  key text not null,              -- e.g. 'verified_badge','priority_map','ad_free_profile'
  value jsonb not null default 'true'::jsonb,
  unique (plan_id, key)
);

-- Seed the 5 Nigerian plans (spec A). Admin can edit prices in Phase 5.
insert into public.business_plans (tier, country_code, currency_code, name, description, price_amount, duration_days, location_capacity) values
  ('basic',    'NG','NGN','Basic Listing','Public listing with standard map pin and basic business information.',1000,0,1),
  ('verified', 'NG','NGN','Verified','Verification process, verified badge, enhanced profile, SEO and management tools. Covers up to 3 selected locations.',7000,365,3),
  ('featured', 'NG','NGN','Featured','Featured visibility, priority placement, highlighted map markers, competitor-ad exclusion on own profile. Applies to selected verified locations.',35000,365,3),
  ('growth',   'NG','NGN','Growth','Advanced analytics, promotional tools, search visibility analytics, priority support.',75000,365,3),
  ('scaling',  'NG','NGN','Scaling','Multiple locations, branch management, centralized analytics, enterprise support.',150000,365,10);

-- Entitlements per tier (configurable - admin can add more in Phase 5)
insert into public.plan_entitlements (plan_id, key, value)
select p.id, e.key, e.value
from public.business_plans p
cross join (values
  ('basic','public_listing','true'::jsonb),
  ('basic','standard_map_pin','true'::jsonb),
  ('basic','basic_profile','true'::jsonb),
  ('verified','verification_process','true'::jsonb),
  ('verified','verified_badge','true'::jsonb),
  ('verified','enhanced_profile','true'::jsonb),
  ('verified','seo_enhancements','true'::jsonb),
  ('featured','featured_visibility','true'::jsonb),
  ('featured','priority_placement','true'::jsonb),
  ('featured','highlighted_map_markers','true'::jsonb),
  ('featured','ad_free_profile','true'::jsonb),
  ('growth','advanced_analytics','true'::jsonb),
  ('growth','promotional_tools','true'::jsonb),
  ('growth','search_visibility_analytics','true'::jsonb),
  ('growth','priority_support','true'::jsonb),
  ('scaling','branch_management','true'::jsonb),
  ('scaling','centralized_analytics','true'::jsonb),
  ('scaling','location_specific_seo','true'::jsonb)
) as e(key,value)
where p.country_code = 'NG';

alter table public.business_plans enable row level security;
alter table public.plan_entitlements enable row level security;

create policy "plans_public_read" on public.business_plans for select to anon, authenticated using (is_active or public.has_permission('pricing.manage'));
create policy "plans_admin_write" on public.business_plans for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));
create policy "entitlements_public_read" on public.plan_entitlements for select to anon, authenticated using (true);
create policy "entitlements_admin_write" on public.plan_entitlements for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));
'@

# ---------- Migration: subscriptions + locked locations ----------
Save-File "supabase/migrations/20261215000012_subscriptions.sql" @'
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
'@

# ---------- Migration: events + promotions ----------
Save-File "supabase/migrations/20261215000013_events.sql" @'
-- Phase 3: events ecosystem.
-- Every event requires ONE approved host business location (enforced by FK + RLS).
-- Moderation_status is INDEPENDENT of the host business's moderation status.

create table public.event_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  icon text,
  sort_order int not null default 0,
  is_active boolean not null default true
);

insert into public.event_categories (name, slug, sort_order) values
  ('Conference','conference',1),('Concert','concert',2),('Festival','festival',3),
  ('Business Event','business-event',4),('Seminar','seminar',5),('Workshop','workshop',6),
  ('Exhibition','exhibition',7),('Networking','networking',8),('Sports','sports',9),
  ('Community','community',10),('Religious','religious',11),('Entertainment','entertainment',12);

create type public.event_moderation_status as enum ('pending_review','approved','rejected','removed');
create type public.promotion_status as enum ('draft','pending_payment','scheduled','active','paused','expired','ended');

create table public.events (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  organizer_id uuid not null references public.profiles(id),
  host_business_location_id uuid not null references public.business_locations(id),
  category_id uuid not null references public.event_categories(id),
  name text not null,
  description text,
  image_url text,
  video_url text,
  venue_name text,
  address_line1 text,
  city text,
  state_region text,
  country_code text references public.countries(code),
  latitude double precision,
  longitude double precision,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  ticket_url text,
  registration_url text,
  organizer_name text,
  organizer_contact text,
  is_featured boolean not null default false,
  moderation_status public.event_moderation_status not null default 'pending_review',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger events_updated_at before update on public.events
  for each row execute function public.set_updated_at();
create index events_slug_idx on public.events(slug);
create index events_dates_idx on public.events(starts_at, ends_at);
create index events_host_idx on public.events(host_business_location_id);
create index events_public_idx on public.events(moderation_status, starts_at desc);

-- Event promotion campaigns. Backend MUST calculate price (never trust browser amount).
-- Campaign stops at LEAST(promotion_end, event_end).
create table public.event_promotions (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  organizer_id uuid not null references public.profiles(id),
  objective text,
  placement text,
  target_country text,
  target_state text,
  target_city text,
  target_audience jsonb,
  currency_code text references public.currencies(code),
  calculated_amount numeric(12,2) not null,
  amount_paid numeric(12,2) not null default 0,
  estimated_impressions int,
  promotion_start timestamptz not null,
  promotion_end timestamptz not null,
  status public.promotion_status not null default 'draft',
  payment_status public.payment_status not null default 'unpaid',
  external_transaction_id text,
  impressions int not null default 0,
  clicks int not null default 0,
  registrations int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger event_promotions_updated_at before update on public.event_promotions
  for each row execute function public.set_updated_at();
create index promos_event_idx on public.event_promotions(event_id);
create index promos_status_idx on public.event_promotions(status, promotion_end);

alter table public.event_categories enable row level security;
alter table public.events enable row level security;
alter table public.event_promotions enable row level security;

create policy "event_cats_public_read" on public.event_categories
  for select to anon, authenticated using (is_active or public.has_permission('categories.manage'));
create policy "event_cats_admin_write" on public.event_categories for all to authenticated
  using (public.has_permission('categories.manage')) with check (public.has_permission('categories.manage'));

-- Public events: approved and within date window (or past events for archive)
create policy "events_public_read" on public.events
  for select to anon, authenticated
  using (
    moderation_status = 'approved'
    or (organizer_id = auth.uid())
    or public.is_admin()
  );
create policy "events_insert_own" on public.events
  for insert to authenticated
  with check (
    organizer_id = auth.uid()
    and exists (
      select 1 from public.business_locations bl
      join public.businesses b on b.id = bl.business_id
      where bl.id = host_business_location_id
        and b.owner_id = auth.uid()
        and bl.moderation_status = 'approved'
        and b.moderation_status = 'approved'
    )
  );
create policy "events_update_own" on public.events
  for update to authenticated
  using (organizer_id = auth.uid() or public.is_admin())
  with check (organizer_id = auth.uid() or public.is_admin());

create policy "promos_organizer_or_admin" on public.event_promotions
  for all to authenticated
  using (organizer_id = auth.uid() or public.is_admin())
  with check (organizer_id = auth.uid() or public.is_admin());
'@

# ---------- Server actions: subscriptions ----------
Save-File "src/lib/subscriptions/actions.ts" @'
"use server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import type { ActionState } from "@/lib/validation";

const purchaseSchema = z.object({
  planId: z.string().uuid(),
  locationIds: z.array(z.string().uuid()).min(1),
});

// Create a subscription in pending_payment state. Phase 4 will activate on verified payment.
export async function purchasePlan(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to purchase a plan." };
  const planId = formData.get("planId");
  const rawLocs = formData.getAll("locationIds");
  const parsed = purchaseSchema.safeParse({ planId, locationIds: rawLocs });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const { data: plan, error: planErr } = await supabase
    .from("business_plans").select("*").eq("id", parsed.data.planId).eq("is_active", true).single();
  if (planErr || !plan) return { ok: false, message: null, error: "Plan not found or unavailable." };

  if (parsed.data.locationIds.length > plan.location_capacity) {
    return { ok: false, message: null, error: `This plan covers up to ${plan.location_capacity} locations. You selected ${parsed.data.locationIds.length}.` };
  }

  // Verify all locations are owned by the current user.
  const { data: owned } = await supabase.from("business_locations").select("id").in("id", parsed.data.locationIds);
  const ownedIds = new Set((owned ?? []).map((r) => r.id));
  if (ownedIds.size !== parsed.data.locationIds.length) {
    return { ok: false, message: null, error: "One or more locations are not yours." };
  }

  const startsAt = new Date();
  const expiresAt = plan.duration_days > 0
    ? new Date(startsAt.getTime() + plan.duration_days * 86400000)
    : null;

  const { data: sub, error: subErr } = await supabase
    .from("subscriptions").insert({
      owner_id: user.id, plan_id: plan.id,
      country_code: plan.country_code, currency_code: plan.currency_code,
      amount_paid: 0, amount_snapshot: plan.price_amount,
      payment_status: "unpaid", status: "pending_payment",
      starts_at: startsAt.toISOString(),
      renews_at: expiresAt?.toISOString() ?? null,
      expires_at: expiresAt?.toISOString() ?? null,
    }).select("id").single();
  if (subErr || !sub) return { ok: false, message: null, error: subErr?.message || "Failed to create subscription." };

  const { error: locErr } = await supabase.from("subscription_locations").insert(
    parsed.data.locationIds.map((lid) => ({ subscription_id: sub.id, business_location_id: lid }))
  );
  if (locErr) return { ok: false, message: null, error: locErr.message };

  revalidatePath("/dashboard/businesses");
  return {
    ok: true, error: null,
    message: `${plan.name} selected for ${parsed.data.locationIds.length} location(s). Proceed to payment in Phase 4.`,
  };
}

// Upgrade: carry locations forward from previous sub.
export async function upgradePlan(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to upgrade." };
  const previousSubId = formData.get("previousSubId");
  const newPlanId = formData.get("newPlanId");
  if (typeof previousSubId !== "string" || typeof newPlanId !== "string") {
    return { ok: false, message: null, error: "Invalid upgrade request." };
  }

  const supabase = await createClient();
  const { data: prev } = await supabase.from("subscriptions").select("*").eq("id", previousSubId).single();
  if (!prev || prev.owner_id !== user.id) return { ok: false, message: null, error: "Previous subscription not found." };

  const { data: newPlan } = await supabase.from("business_plans").select("*").eq("id", newPlanId).eq("is_active", true).single();
  if (!newPlan) return { ok: false, message: null, error: "New plan not available." };

  const { data: prevLocs } = await supabase.from("subscription_locations").select("business_location_id").eq("subscription_id", prev.id);
  const carryIds = (prevLocs ?? []).map((l) => l.business_location_id);
  if (carryIds.length > newPlan.location_capacity) {
    return { ok: false, message: null, error: `The ${newPlan.name} plan supports ${newPlan.location_capacity} locations; your previous subscription covered ${carryIds.length}.` };
  }

  // Mark old sub expired (preserve history)
  await supabase.from("subscription_history").insert({
    subscription_id: prev.id, previous_status: prev.status, new_status: "expired", reason: "Upgraded to new plan",
  });
  await supabase.from("subscriptions").update({ status: "expired" }).eq("id", prev.id);

  const startsAt = new Date();
  const expiresAt = newPlan.duration_days > 0
    ? new Date(startsAt.getTime() + newPlan.duration_days * 86400000) : null;

  const { data: newSub } = await supabase.from("subscriptions").insert({
    owner_id: user.id, plan_id: newPlan.id,
    country_code: newPlan.country_code, currency_code: newPlan.currency_code,
    amount_paid: 0, amount_snapshot: newPlan.price_amount,
    payment_status: "unpaid", status: "pending_payment",
    starts_at: startsAt.toISOString(),
    renews_at: expiresAt?.toISOString() ?? null,
    expires_at: expiresAt?.toISOString() ?? null,
  }).select("id").single();
  if (!newSub) return { ok: false, message: null, error: "Upgrade failed to create." };

  await supabase.from("subscription_locations").insert(
    carryIds.map((lid) => ({ subscription_id: newSub.id, business_location_id: lid, carried_from_id: prev.id }))
  );

  revalidatePath("/dashboard/businesses");
  return { ok: true, error: null, message: `Upgraded to ${newPlan.name}. ${carryIds.length} location(s) carried forward.` };
}
'@

# ---------- Server actions: events ----------
Save-File "src/lib/events/actions.ts" @'
"use server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { slugify } from "@/lib/slug";
import type { ActionState } from "@/lib/validation";

const eventSchema = z.object({
  name: z.string().trim().min(3).max(140),
  categoryId: z.string().uuid(),
  hostLocationId: z.string().uuid(),
  description: z.string().trim().max(3000).optional().or(z.literal("")),
  venueName: z.string().trim().min(2).max(200),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  city: z.string().trim().max(80).optional().or(z.literal("")),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  countryCode: z.string().length(2).optional().or(z.literal("")),
  latitude: z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(-90).max(90).optional()),
  longitude: z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(-180).max(180).optional()),
  startsAt: z.string().datetime(),
  endsAt: z.string().datetime(),
  organizerName: z.string().trim().max(140).optional().or(z.literal("")),
  organizerContact: z.string().trim().max(140).optional().or(z.literal("")),
  ticketUrl: z.string().trim().url().optional().or(z.literal("")),
  registrationUrl: z.string().trim().url().optional().or(z.literal("")),
});

export async function createEvent(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "Sign in to create an event." };

  const parsed = eventSchema.safeParse({
    name: formData.get("name"),
    categoryId: formData.get("categoryId"),
    hostLocationId: formData.get("hostLocationId"),
    description: formData.get("description"),
    venueName: formData.get("venueName"),
    addressLine1: formData.get("addressLine1"),
    city: formData.get("city"),
    stateRegion: formData.get("stateRegion"),
    countryCode: formData.get("countryCode"),
    latitude: formData.get("latitude"),
    longitude: formData.get("longitude"),
    startsAt: formData.get("startsAt"),
    endsAt: formData.get("endsAt"),
    organizerName: formData.get("organizerName"),
    organizerContact: formData.get("organizerContact"),
    ticketUrl: formData.get("ticketUrl"),
    registrationUrl: formData.get("registrationUrl"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const { data: loc } = await supabase
    .from("business_locations")
    .select("id,business_id,businesses(owner_id,moderation_status),moderation_status")
    .eq("id", parsed.data.hostLocationId).single();

  if (!loc) return { ok: false, message: null, error: "Host location not found." };
  const biz = (loc as any).businesses;
  if (!biz || biz.owner_id !== user.id) return { ok: false, message: null, error: "You don't own this location." };
  if (biz.moderation_status !== "approved" || loc.moderation_status !== "approved") {
    return { ok: false, message: null, error: "The host location must be approved before hosting events." };
  }

  const baseSlug = slugify(parsed.data.name);
  let slug = baseSlug;
  for (let n = 1; n < 100; n++) {
    const { data: existing } = await supabase.from("events").select("id").eq("slug", slug).maybeSingle();
    if (!existing) break;
    slug = `${baseSlug}-${n}`;
  }

  const { data: ev, error: evErr } = await supabase.from("events").insert({
    slug, organizer_id: user.id, host_business_location_id: parsed.data.hostLocationId,
    category_id: parsed.data.categoryId, name: parsed.data.name,
    description: parsed.data.description || null,
    venue_name: parsed.data.venueName, address_line1: parsed.data.addressLine1 || null,
    city: parsed.data.city || null, state_region: parsed.data.stateRegion || null,
    country_code: parsed.data.countryCode || null,
    latitude: parsed.data.latitude ?? null, longitude: parsed.data.longitude ?? null,
    starts_at: parsed.data.startsAt, ends_at: parsed.data.endsAt,
    organizer_name: parsed.data.organizerName || null,
    organizer_contact: parsed.data.organizerContact || null,
    ticket_url: parsed.data.ticketUrl || null,
    registration_url: parsed.data.registrationUrl || null,
  }).select("id,slug").single();

  if (evErr || !ev) return { ok: false, message: null, error: evErr?.message || "Failed to create event." };
  revalidatePath("/dashboard/events");
  revalidatePath("/events");
  return { ok: true, error: null, message: `Event submitted for review: ${ev.slug}` };
}
'@

# ---------- Dashboard: My Businesses with plans + upgrade flow ----------
Save-File "src/app/(dashboard)/dashboard/businesses/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import { ExternalLink, PlusCircle, Trophy, Zap } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "My Businesses" };

export default async function MyBusinessesPage() {
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select(`
      id, name, slug, verification_status, moderation_status, publication_status, created_at, logo_url,
      locations:business_locations(
        id, name, city, country_code, moderation_status,
        subscription_locations(
          subscription_id,
          subscriptions(status, business_plans(tier, name, currency_code, price_amount))
        )
      )
    `)
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });

  const { data: plans } = await supabase
    .from("business_plans").select("*").eq("country_code", "NG").eq("is_active", true).order("price_amount");

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">{businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}</p>
        </div>
        <ButtonLink href="/dashboard/businesses/new"><PlusCircle className="size-4" /> Add a business</ButtonLink>
      </div>

      {plans && plans.length > 0 && (
        <Card className="p-4">
          <p className="mb-3 text-sm font-extrabold text-navy-900">Available plans (Nigeria)</p>
          <div className="grid gap-3 md:grid-cols-5">
            {plans.map((p) => (
              <div key={p.id} className="rounded-lg border border-line bg-soft p-3">
                <p className="text-sm font-bold text-navy-900">{p.name}</p>
                <p className="text-xs text-navy-600">₦{Number(p.price_amount).toLocaleString()}{p.duration_days > 0 ? ` / year` : " (one-off)"}</p>
                <p className="mt-1 text-[11px] text-navy-600">{p.location_capacity} location{p.location_capacity === 1 ? "" : "s"}</p>
              </div>
            ))}
          </div>
        </Card>
      )}

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">Submit your first business to appear on OrizzonSearch Business.</p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b: any) => {
          const locs = (b.locations ?? []) as any[];
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          const activePlans = new Map<string, any>();
          locs.forEach((l: any) => (l.subscription_locations ?? []).forEach((sl: any) => {
            if (sl.subscriptions && ["active","trial"].includes(sl.subscriptions.status)) activePlans.set(l.id, sl.subscriptions);
          }));
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? <img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />
                    : <span className="text-lg font-bold">{b.name.charAt(0)}</span>}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">{locs.length} location{locs.length === 1 ? "" : "s"}</p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>
                      {b.moderation_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>
                      {b.verification_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={published ? "success" : "neutral"}>{published ? "live" : "not published"}</Badge>
                  </div>
                </div>
              </div>
              <div className="border-t border-line px-4 py-2 text-[11px] text-navy-600">
                {activePlans.size > 0 && (
                  <p className="flex items-center gap-1">
                    <Trophy className="size-3 text-brand-600" />
                    {activePlans.size} location{activePlans.size === 1 ? "" : "s"} on paid plan
                  </p>
                )}
              </div>
              <div className="flex gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">Manage</ButtonLink>
                <ButtonLink href={`/dashboard/businesses/${b.id}/plans`} size="sm">
                  <Zap className="size-4" /> Plans
                </ButtonLink>
                {published && (
                  <Link href={`/biz/${b.slug}`} className="inline-flex items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft">
                    <ExternalLink className="size-4" />
                  </Link>
                )}
              </div>
            </Card>
          );
        })}
      </div>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/businesses/[id]/plans/page.tsx" @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, Check, Zap } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";
import { PlanSelector } from "./plan-selector";

export const metadata: Metadata = { title: "Business plans" };

export default async function PlansPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();

  const { data: b } = await supabase
    .from("businesses").select("*").eq("id", id).eq("owner_id", user.id).single();
  if (!b) notFound();

  const { data: locs } = await supabase
    .from("business_locations")
    .select(`
      id, name, city, country_code, moderation_status,
      subscription_locations(
        subscription_id,
        subscriptions(id, status, expires_at, plan_id, business_plans(tier, name))
      )
    `)
    .eq("business_id", id);

  const { data: plans } = await supabase
    .from("business_plans").select("*").eq("country_code", "NG").eq("is_active", true).order("price_amount");

  const { data: subs } = await supabase
    .from("subscriptions").select("*").eq("owner_id", user.id).in("status", ["active","trial","pending_payment"]);

  return (
    <div className="space-y-4">
      <Link href="/dashboard/businesses" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> All businesses
      </Link>
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">{b.name} — Plans</h1>
        <p className="text-sm text-navy-600">
          Select locations and choose a plan. Paid features activate after payment verification in Phase 4.
        </p>
      </div>

      <Card className="p-5">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Your locations</h2>
        <div className="space-y-2">
          {(locs ?? []).map((l: any) => {
            const activeSub = (l.subscription_locations ?? [])
              .map((sl: any) => sl.subscriptions)
              .find((s: any) => ["active","trial"].includes(s?.status));
            const plan = activeSub?.business_plans;
            return (
              <div key={l.id} className="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
                <div>
                  <p className="text-sm font-bold text-navy-900">{l.name}</p>
                  <p className="text-xs text-navy-600">{[l.city, l.country_code].filter(Boolean).join(", ")}</p>
                </div>
                <div className="flex items-center gap-2">
                  {plan ? (
                    <Badge tone="brand"><Check className="size-3" /> {plan.name}</Badge>
                  ) : (
                    <Badge tone="neutral">No plan</Badge>
                  )}
                  <Badge tone={l.moderation_status === "approved" ? "success" : "accent"}>
                    {l.moderation_status.replaceAll("_"," ")}
                  </Badge>
                </div>
              </div>
            );
          })}
        </div>
      </Card>

      <PlanSelector
        businessId={b.id}
        locations={(locs ?? []).map((l: any) => ({ id: l.id, name: l.name, city: l.city, country: l.country_code }))}
        plans={plans ?? []}
        existingSubs={subs ?? []}
      />

      <div className="rounded-lg bg-soft p-4 text-xs text-navy-600">
        <p className="mb-1 font-bold text-navy-900">How plans work</p>
        <ul className="list-disc space-y-1 pl-4">
          <li><b>Basic ₦1,000</b> — per location, public listing.</li>
          <li><b>Verified ₦7,000/year</b> — up to 3 selected locations, verified badge after approval.</li>
          <li><b>Featured ₦35,000/year</b> — selected verified locations get priority placement.</li>
          <li><b>Growth ₦75,000/year</b> — advanced analytics + promotional tools.</li>
          <li><b>Scaling ₦150,000/year</b> — multiple locations, centralized analytics.</li>
          <li>Upgrades preserve your selected locations automatically.</li>
          <li>Payments will be processed in Phase 4. Until then, subscriptions stay in <i>pending_payment</i>.</li>
        </ul>
      </div>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/businesses/[id]/plans/plan-selector.tsx" @'
"use client";
import { useState, useTransition, useEffect } from "react";
import { Check, Zap } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { useToast } from "@/components/toast";
import { purchasePlan } from "@/lib/subscriptions/actions";
import { initialActionState } from "@/lib/validation";

type Location = { id: string; name: string; city: string | null; country: string | null };
type Plan = { id: string; tier: string; name: string; price_amount: any; duration_days: number; location_capacity: number; description: string | null };

export function PlanSelector({ businessId, locations, plans }: {
  businessId: string; locations: Location[]; plans: Plan[]; existingSubs: any[];
}) {
  const [selectedPlan, setSelectedPlan] = useState<string | null>(null);
  const [selectedLocs, setSelectedLocs] = useState<Set<string>>(new Set());
  const [state, setState] = useState(initialActionState);
  const [pending, start] = useTransition();
  const { push } = useToast();

  const plan = plans.find((p) => p.id === selectedPlan);
  const canSelect = (locId: string) => !plan || selectedLocs.size < plan.location_capacity || selectedLocs.has(locId);

  function toggleLoc(locId: string) {
    const next = new Set(selectedLocs);
    if (next.has(locId)) next.delete(locId);
    else if (plan && next.size >= plan.location_capacity) {
      push(`This plan covers up to ${plan.location_capacity} location(s)`, "error"); return;
    } else next.add(locId);
    setSelectedLocs(next);
  }

  async function submit() {
    if (!selectedPlan) return push("Select a plan first", "error");
    if (selectedLocs.size === 0) return push("Select at least one location", "error");
    start(async () => {
      const fd = new FormData();
      fd.set("planId", selectedPlan);
      selectedLocs.forEach((id) => fd.append("locationIds", id));
      const r = await purchasePlan(initialActionState, fd);
      setState(r);
      if (r.ok) push(r.message ?? "Plan selected", "success");
      else push(r.error ?? "Failed", "error");
    });
  }

  if (plans.length === 0) {
    return <Card className="p-5 text-sm text-navy-600">No plans available for your region yet.</Card>;
  }

  return (
    <div className="space-y-4">
      <Card className="p-5">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Choose a plan</h2>
        <div className="grid gap-3 md:grid-cols-3 lg:grid-cols-5">
          {plans.map((p) => (
            <button
              key={p.id}
              onClick={() => { setSelectedPlan(p.id); setSelectedLocs(new Set()); }}
              className={`rounded-xl border p-4 text-left transition-all ${selectedPlan === p.id ? "border-primary-600 bg-primary-50 ring-2 ring-primary-200" : "border-line bg-white hover:border-brand-600"}`}
            >
              <p className="text-sm font-extrabold text-navy-900">{p.name}</p>
              <p className="mt-1 text-lg font-extrabold text-primary-700">
                ₦{Number(p.price_amount).toLocaleString()}
                <span className="text-xs font-normal text-navy-600">{p.duration_days > 0 ? " / year" : ""}</span>
              </p>
              <p className="mt-1 text-[11px] text-navy-600">{p.location_capacity} location{p.location_capacity === 1 ? "" : "s"}</p>
            </button>
          ))}
        </div>
      </Card>

      {plan && (
        <Card className="p-5">
          <h2 className="mb-1 text-sm font-extrabold text-navy-900">Select locations</h2>
          <p className="mb-3 text-xs text-navy-600">
            {plan.tier === "verified"
              ? "Choose up to 3 business locations to include in your Verified plan. These stay locked for the subscription term."
              : `Select up to ${plan.location_capacity} location(s) for ${plan.name}.`}
          </p>
          <div className="space-y-2">
            {locations.map((l) => (
              <label key={l.id}
                className={`flex cursor-pointer items-center justify-between gap-3 rounded-lg border p-3 ${selectedLocs.has(l.id) ? "border-primary-600 bg-primary-50" : "border-line bg-white"} ${canSelect(l.id) ? "" : "opacity-50"}`}>
                <div className="flex items-center gap-3">
                  <input type="checkbox" checked={selectedLocs.has(l.id)} onChange={() => toggleLoc(l.id)} disabled={!canSelect(l.id)} />
                  <div>
                    <p className="text-sm font-bold text-navy-900">{l.name}</p>
                    <p className="text-xs text-navy-600">{[l.city, l.country].filter(Boolean).join(", ")}</p>
                  </div>
                </div>
                {selectedLocs.has(l.id) && <Check className="size-5 text-primary-700" />}
              </label>
            ))}
          </div>
          <div className="mt-4 flex items-center justify-between">
            <p className="text-xs text-navy-600">{selectedLocs.size} / {plan.location_capacity} selected</p>
            <Button onClick={submit} disabled={pending || selectedLocs.size === 0}>
              {pending ? "Processing…" : <><Zap className="size-4" /> Select {plan.name}</>}
            </Button>
          </div>
        </Card>
      )}
    </div>
  );
}
'@

# ---------- Dashboard: events ----------
Save-File "src/app/(dashboard)/dashboard/events/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import { Calendar, PlusCircle } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "My Events" };

export default async function EventsPage() {
  const user = await requireUser("/dashboard/events");
  const supabase = await createClient();
  const { data: events } = await supabase
    .from("events")
    .select("id, slug, name, starts_at, ends_at, moderation_status, event_categories(name)")
    .eq("organizer_id", user.id)
    .order("created_at", { ascending: false });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Events</h1>
          <p className="text-sm text-navy-600">{events?.length ?? 0} event{(events?.length ?? 0) === 1 ? "" : "s"}</p>
        </div>
        <ButtonLink href="/dashboard/events/new"><PlusCircle className="size-4" /> Create event</ButtonLink>
      </div>

      {(!events || events.length === 0) && (
        <Card className="p-10 text-center">
          <Calendar className="mx-auto mb-2 size-8 text-primary-600" />
          <p className="text-lg font-bold text-navy-900">No events yet</p>
          <p className="mt-1 text-sm text-navy-600">
            Create events hosted by your approved business locations.
          </p>
          <ButtonLink href="/dashboard/events/new" className="mt-4 inline-flex">Create first event</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(events ?? []).map((e: any) => {
          const startsAt = new Date(e.starts_at);
          const isPast = startsAt < new Date();
          return (
            <Card key={e.id} className="p-4">
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <p className="line-clamp-2 text-base font-extrabold text-navy-900">{e.name}</p>
                  <p className="text-xs text-navy-600">{e.event_categories?.name}</p>
                </div>
                <Badge tone={e.moderation_status === "approved" ? "success" : e.moderation_status === "rejected" ? "danger" : "accent"}>
                  {e.moderation_status.replaceAll("_"," ")}
                </Badge>
              </div>
              <p className="mt-2 text-xs text-navy-600">
                {startsAt.toLocaleDateString()} at {startsAt.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                {isPast && " (past)"}
              </p>
              {e.moderation_status === "approved" && (
                <Link href={`/event/${e.slug}`} className="mt-3 inline-flex text-xs font-semibold text-primary-700">
                  View public page →
                </Link>
              )}
            </Card>
          );
        })}
      </div>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/events/new/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";
import { EventForm } from "./event-form";

export const metadata: Metadata = { title: "Create event" };

export default async function NewEventPage() {
  const user = await requireUser("/dashboard/events");
  const supabase = await createClient();

  const { data: businesses } = await supabase
    .from("businesses").select("id,name").eq("owner_id", user.id);
  const businessIds = (businesses ?? []).map((b) => b.id);

  const { data: locations } = businessIds.length
    ? await supabase.from("business_locations")
        .select("id,name,business_id,city,country_code,moderation_status")
        .in("business_id", businessIds).eq("moderation_status", "approved")
    : { data: [] };

  const { data: cats } = await supabase
    .from("event_categories").select("*").eq("is_active", true).order("sort_order");

  const hasVerified = true; // eligibility check simplified: approved locations gate this in RLS

  return (
    <div className="space-y-4">
      <Link href="/dashboard/events" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> My events
      </Link>
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Create an event</h1>
        <p className="text-sm text-navy-600">
          Events must be hosted by an approved business location. Submissions are reviewed before publication.
        </p>
      </div>

      {(locations ?? []).length === 0 ? (
        <Card className="p-8 text-center text-sm text-navy-600">
          No approved business locations yet. Submit and get a business approved before creating events.
        </Card>
      ) : (
        <EventForm
          categories={cats ?? []}
          locations={(locations ?? []).map((l: any) => ({
            id: l.id, name: l.name, business_id: l.business_id,
            city: l.city, country: l.country_code,
          }))}
          businesses={businesses ?? []}
        />
      )}
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/events/new/event-form.tsx" @'
"use client";
import { useActionState, useEffect } from "react";
import { createEvent } from "@/lib/events/actions";
import { initialActionState } from "@/lib/validation";
import { Button, Card, Field, Input, Select, Textarea, Spinner } from "@/components/ui";
import { useToast } from "@/components/toast";

export function EventForm({ categories, locations, businesses }: {
  categories: any[]; locations: any[]; businesses: any[];
}) {
  const [state, action, pending] = useActionState(createEvent, initialActionState);
  const { push } = useToast();

  useEffect(() => {
    if (state.ok && state.message) push(state.message, "success");
    if (state.error) push(state.error, "error");
  }, [state, push]);

  const bizName = (id: string) => businesses.find((b) => b.id === id)?.name ?? "";

  return (
    <form action={action} className="space-y-4">
      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Event details</h2>
        <Field label="Event name" htmlFor="name">
          <Input id="name" name="name" required maxLength={140} placeholder="Abuja Business Summit 2026" />
        </Field>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Category" htmlFor="categoryId">
            <Select id="categoryId" name="categoryId" required>
              <option value="">Select category</option>
              {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
            </Select>
          </Field>
          <Field label="Host business location" htmlFor="hostLocationId">
            <Select id="hostLocationId" name="hostLocationId" required>
              <option value="">Select location</option>
              {locations.map((l) => (
                <option key={l.id} value={l.id}>{bizName(l.business_id)} — {l.name}</option>
              ))}
            </Select>
          </Field>
        </div>
        <Field label="Description" htmlFor="description">
          <Textarea id="description" name="description" rows={5} maxLength={3000} />
        </Field>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Schedule</h2>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Start" htmlFor="startsAt">
            <Input id="startsAt" name="startsAt" type="datetime-local" required />
          </Field>
          <Field label="End" htmlFor="endsAt">
            <Input id="endsAt" name="endsAt" type="datetime-local" required />
          </Field>
        </div>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Venue</h2>
        <Field label="Venue name" htmlFor="venueName">
          <Input id="venueName" name="venueName" required maxLength={200} />
        </Field>
        <Field label="Street address" htmlFor="addressLine1">
          <Input id="addressLine1" name="addressLine1" maxLength={200} />
        </Field>
        <div className="grid gap-3 md:grid-cols-3">
          <Field label="City" htmlFor="city"><Input id="city" name="city" maxLength={80} /></Field>
          <Field label="State / region" htmlFor="stateRegion"><Input id="stateRegion" name="stateRegion" maxLength={80} /></Field>
          <Field label="Country" htmlFor="countryCode">
            <Select id="countryCode" name="countryCode">
              <option value="">Select</option>
              <option value="NG">Nigeria</option><option value="GH">Ghana</option>
              <option value="GB">United Kingdom</option><option value="US">United States</option>
            </Select>
          </Field>
        </div>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Latitude (optional)" htmlFor="latitude"><Input id="latitude" name="latitude" type="number" step="any" /></Field>
          <Field label="Longitude (optional)" htmlFor="longitude"><Input id="longitude" name="longitude" type="number" step="any" /></Field>
        </div>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Organizer & registration</h2>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Organizer name" htmlFor="organizerName"><Input id="organizerName" name="organizerName" maxLength={140} /></Field>
          <Field label="Organizer contact" htmlFor="organizerContact"><Input id="organizerContact" name="organizerContact" maxLength={140} /></Field>
          <Field label="Ticket URL" htmlFor="ticketUrl"><Input id="ticketUrl" name="ticketUrl" type="url" placeholder="https://" /></Field>
          <Field label="Registration URL" htmlFor="registrationUrl"><Input id="registrationUrl" name="registrationUrl" type="url" placeholder="https://" /></Field>
        </div>
      </Card>

      {state.error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{state.error}</p>}
      {state.message && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{state.message}</p>}

      <div className="flex justify-end">
        <Button type="submit" disabled={pending}>{pending && <Spinner />} Submit for review</Button>
      </div>
    </form>
  );
}
'@

# ---------- Public events discovery ----------
Save-File "src/app/(public)/events/page.tsx" @'
import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { Calendar, MapPin } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card, SectionHeader, ButtonLink } from "@/components/ui";

export const metadata: Metadata = { title: "Events" };

export default async function EventsPage({ searchParams }: { searchParams: Promise<{ category?: string; city?: string }> }) {
  const sp = await searchParams;
  const supabase = await createClient();

  const { data: cats } = await supabase.from("event_categories").select("*").eq("is_active", true).order("sort_order");

  let query = supabase
    .from("events")
    .select("id,slug,name,starts_at,ends_at,image_url,city,country_code,venue_name,event_categories(name)")
    .eq("moderation_status", "approved")
    .gte("ends_at", new Date(Date.now() - 86400000).toISOString())
    .order("starts_at");

  if (sp.category) query = query.eq("category_id", sp.category);
  if (sp.city) query = query.ilike("city", `%${sp.city}%`);
  const { data: events } = await query.limit(24);

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Events" subtitle="Discover conferences, workshops and experiences near you" />

      <div className="mb-6 flex flex-wrap gap-2">
        <Link href="/events" className="rounded-full border border-line bg-white px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-soft">All categories</Link>
        {(cats ?? []).map((c) => (
          <Link key={c.id} href={`/events?category=${c.id}`}
            className="rounded-full border border-line bg-white px-3 py-1.5 text-xs font-semibold text-navy-700 hover:bg-soft">
            {c.name}
          </Link>
        ))}
      </div>

      {(!events || events.length === 0) ? (
        <Card className="p-10 text-center">
          <p className="text-sm text-navy-600">No approved events yet. Create your first event in the business workspace.</p>
          <ButtonLink href="/dashboard/events/new" className="mt-4 inline-flex">Create an event</ButtonLink>
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
          {events.map((e: any) => {
            const starts = new Date(e.starts_at);
            return (
              <Link key={e.id} href={`/event/${e.slug}`} className="group">
                <Card className="overflow-hidden">
                  <div className="relative h-40 bg-gradient-to-br from-brand-600 to-primary-600">
                    {e.image_url && <Image src={e.image_url} alt="" fill className="object-cover" sizes="(max-width:768px) 100vw, 33vw" />}
                    <div className="absolute left-3 top-3 rounded-lg bg-white px-2 py-1 text-center">
                      <p className="text-[10px] font-bold uppercase text-navy-600">{starts.toLocaleString("en", { month: "short" })}</p>
                      <p className="text-lg font-black text-primary-700 leading-none">{starts.getDate()}</p>
                    </div>
                  </div>
                  <div className="p-4">
                    <p className="line-clamp-2 text-base font-extrabold text-navy-900 group-hover:text-brand-700">{e.name}</p>
                    {e.event_categories && (
                      <span className="mt-1 inline-block rounded-full bg-primary-50 px-2 py-0.5 text-[11px] font-semibold text-primary-700">
                        {e.event_categories.name}
                      </span>
                    )}
                    <p className="mt-2 flex items-center gap-1 text-xs text-navy-600">
                      <Calendar className="size-3.5 text-brand-600" />
                      {starts.toLocaleDateString()} at {starts.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                    </p>
                    {(e.venue_name || e.city) && (
                      <p className="mt-1 flex items-center gap-1 text-xs text-navy-600">
                        <MapPin className="size-3.5 text-brand-600" /> {e.venue_name || e.city}
                      </p>
                    )}
                  </div>
                </Card>
              </Link>
            );
          })}
        </div>
      )}
    </div>
  );
}
'@

# ---------- Public event page ----------
Save-File "src/app/(public)/event/[slug]/page.tsx" @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import { Calendar, ExternalLink, MapPin, Ticket, User } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, buttonClasses } from "@/components/ui";
import { siteUrl } from "@/lib/seo";

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: e } = await supabase.from("events")
    .select("name,description,city,country_code").eq("slug", slug).maybeSingle();
  if (!e) return { title: "Event not found" };
  return {
    title: `${e.name} | OrizzonSearch Business Events`,
    description: e.description ?? "Event on OrizzonSearch Business",
    alternates: { canonical: `/event/${slug}` },
    openGraph: { title: e.name, description: e.description ?? undefined, type: "website" },
  };
}

export default async function EventPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: e } = await supabase.from("events").select(`
    *,
    category:event_categories(name),
    host_location:business_locations(name, city, country_code, latitude, longitude),
    host_business:businesses(name, slug)
  `).eq("slug", slug).eq("moderation_status", "approved").maybeSingle();

  if (!e) notFound();
  const starts = new Date(e.starts_at);
  const ends = new Date(e.ends_at);

  return (
    <div className="mx-auto max-w-4xl px-4 py-8 lg:px-6">
      <div className="mb-3 text-xs text-navy-600">
        <Link href="/" className="hover:text-brand-700">Home</Link>
        <span className="mx-1">/</span>
        <Link href="/events" className="hover:text-brand-700">Events</Link>
        <span className="mx-1">/</span>
        <span className="text-navy-900">{e.name}</span>
      </div>

      <div className="relative h-56 overflow-hidden rounded-xl bg-gradient-to-br from-brand-600 to-primary-600 md:h-80">
        {e.image_url && <Image src={e.image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 896px" />}
      </div>

      <div className="mt-6 grid gap-6 md:grid-cols-[1fr_280px]">
        <div>
          <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{e.name}</h1>
          {e.category && <p className="mt-1 text-sm text-primary-700 font-semibold">{e.category.name}</p>}
          {e.description && <p className="mt-4 whitespace-pre-line text-sm leading-6 text-navy-700">{e.description}</p>}
        </div>
        <Card className="h-fit p-5">
          <p className="mb-3 text-sm font-extrabold text-navy-900">Details</p>
          <div className="space-y-3 text-sm">
            <div className="flex items-start gap-2">
              <Calendar className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="font-semibold text-navy-900">{starts.toLocaleDateString("en", { weekday: "long", month: "long", day: "numeric", year: "numeric" })}</p>
                <p className="text-xs text-navy-600">
                  {starts.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })} - {ends.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                </p>
              </div>
            </div>
            {e.venue_name && (
              <div className="flex items-start gap-2">
                <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <div>
                  <p className="font-semibold text-navy-900">{e.venue_name}</p>
                  <p className="text-xs text-navy-600">{[e.address_line1, e.city, e.state_region, e.country_code].filter(Boolean).join(", ")}</p>
                </div>
              </div>
            )}
            {e.organizer_name && (
              <div className="flex items-start gap-2">
                <User className="mt-0.5 size-4 shrink-0 text-primary-600" />
                <p className="text-navy-900">{e.organizer_name}</p>
              </div>
            )}
          </div>
          <div className="mt-4 space-y-2">
            {e.ticket_url && (
              <a href={e.ticket_url} target="_blank" rel="noopener" className={buttonClasses("primary", "md", "w-full")}>
                <Ticket className="size-4" /> Get tickets
              </a>
            )}
            {e.registration_url && (
              <a href={e.registration_url} target="_blank" rel="noopener" className={buttonClasses("brand", "md", "w-full")}>
                <ExternalLink className="size-4" /> Register
              </a>
            )}
          </div>
          {(e.host_location as any) && (
            <div className="mt-4 border-t border-line pt-3">
              <p className="mb-1 text-xs font-bold uppercase text-navy-600">Hosted by</p>
              <Link href={`/biz/${(e.host_business as any)?.slug}`} className="text-sm font-semibold text-primary-700">
                {(e.host_business as any)?.name} — {(e.host_location as any).city}
              </Link>
            </div>
          )}
        </Card>
      </div>
    </div>
  );
}
'@

# ---------- Wire the Events workspace nav (replace Phase 1 placeholder) ----------
$evNav = Join-Path $root 'src\app\(dashboard)\dashboard\events\page.tsx'
if (!(Test-Path $evNav)) {
  # already created above; nothing to do
}
$promo = Join-Path $root 'src\app\(dashboard)\dashboard\promotions\page.tsx'
$promoContent = @'
import type { Metadata } from "next";
import Link from "next/link";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "Promotions" };

export default function PromotionsPage() {
  return (
    <PhasePlaceholder
      title="Event & Business Promotions"
      phase={3}
      description="Promote approved events with centrally priced campaigns. Campaigns, targeting, payments and analytics are fully implemented in Phase 4."
    />
  );
}
'@
[System.IO.File]::WriteAllText($promo, $promoContent, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "updated promotions placeholder"

Write-Host ""
Write-Host "==============================================" -ForegroundColor Green
Write-Host " Phase 3 files written successfully." -ForegroundColor Green
Write-Host "==============================================" -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "  1. npm install"
Write-Host "  2. npx supabase@latest db push --remote"
Write-Host "  3. npm run build  (check for type errors)"
Write-Host "  4. npm run dev"