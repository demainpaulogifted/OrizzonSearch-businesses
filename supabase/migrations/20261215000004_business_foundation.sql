-- Phase 1: business ownership foundation. Phase 2 extends these tables.
-- Status concepts are SEPARATE: submission/payment vs moderation vs verification vs publication.
create type public.submission_status as enum ('draft','payment_pending','submitted','completed');
create type public.moderation_status as enum ('pending_review','approved','rejected','suspended');
create type public.verification_status as enum ('unverified','pending','verified');
create type public.publication_status as enum ('unpublished','published');
create type public.business_member_role as enum ('owner','manager','editor');

create table public.business_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  icon text,
  image_url text,
  sort_order int not null default 0,
  is_active boolean not null default true
);

insert into public.business_categories (name, slug, icon, sort_order) values
  ('Restaurants & Food','restaurants-food','restaurants',1),
  ('Shopping & Retail','shopping-retail','shopping',2),
  ('Health & Wellness','health-wellness','health',3),
  ('Real Estate & Property','real-estate','realestate',4),
  ('Technology & IT','technology-it','technology',5),
  ('Education & Training','education-training','education',6),
  ('Automotive & Services','automotive','automotive',7),
  ('Business Services','business-services','business',8),
  ('Travel & Tourism','travel-tourism','travel',9);

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  description text,
  category_id uuid references public.business_categories(id),
  logo_url text,
  website text,
  primary_phone text,
  submission_status public.submission_status not null default 'draft',
  moderation_status public.moderation_status not null default 'pending_review',
  verification_status public.verification_status not null default 'unverified',
  publication_status public.publication_status not null default 'unpublished',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger businesses_updated_at before update on public.businesses
  for each row execute function public.set_updated_at();
create index businesses_owner_idx on public.businesses(owner_id);
create index businesses_public_idx on public.businesses(publication_status, moderation_status);

create table public.business_locations (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  address_line1 text,
  address_line2 text,
  country_code text references public.countries(code),
  state_region text,
  city text,
  postal_code text,
  latitude double precision check (latitude between -90 and 90),
  longitude double precision check (longitude between -180 and 180),
  is_primary boolean not null default false,
  moderation_status public.moderation_status not null default 'pending_review',
  verification_status public.verification_status not null default 'unverified',
  publication_status public.publication_status not null default 'unpublished',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger business_locations_updated_at before update on public.business_locations
  for each row execute function public.set_updated_at();
create index business_locations_business_idx on public.business_locations(business_id);
create index business_locations_geo_idx on public.business_locations(country_code, city);

create table public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role public.business_member_role not null default 'owner',
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create or replace function public.is_business_owner(bid uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.businesses b where b.id = bid and b.owner_id = auth.uid());
$$;

create or replace function public.owns_business(bid uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.businesses b where b.id = bid and b.owner_id = auth.uid())
      or exists (select 1 from public.business_members m where m.business_id = bid and m.user_id = auth.uid());
$$;

create or replace function public.add_business_owner_member()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.business_members (business_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict do nothing;
  return new;
end;
$$;
create trigger on_business_created after insert on public.businesses
  for each row execute function public.add_business_owner_member();

alter table public.business_categories enable row level security;
alter table public.businesses enable row level security;
alter table public.business_locations enable row level security;
alter table public.business_members enable row level security;

create policy "categories_public_read" on public.business_categories
  for select to anon, authenticated using (is_active or public.has_permission('categories.manage'));
create policy "categories_admin_write" on public.business_categories
  for all to authenticated
  using (public.has_permission('categories.manage')) with check (public.has_permission('categories.manage'));

create policy "businesses_select" on public.businesses
  for select to anon, authenticated
  using (
    (publication_status = 'published' and moderation_status = 'approved')
    or public.owns_business(id) or public.is_admin()
  );
create policy "businesses_insert_own" on public.businesses
  for insert to authenticated with check (owner_id = auth.uid());
create policy "businesses_update_own_or_admin" on public.businesses
  for update to authenticated
  using (public.owns_business(id) or public.is_admin())
  with check (public.owns_business(id) or public.is_admin());
create policy "businesses_delete_owner_or_admin" on public.businesses
  for delete to authenticated using (owner_id = auth.uid() or public.is_admin());

create policy "locations_select" on public.business_locations
  for select to anon, authenticated
  using (
    (publication_status = 'published' and moderation_status = 'approved'
      and exists (select 1 from public.businesses b
                  where b.id = business_id
                    and b.publication_status = 'published' and b.moderation_status = 'approved'))
    or public.owns_business(business_id) or public.is_admin()
  );
create policy "locations_insert_own_or_admin" on public.business_locations
  for insert to authenticated
  with check (public.owns_business(business_id) or public.is_admin());
create policy "locations_update_own_or_admin" on public.business_locations
  for update to authenticated
  using (public.owns_business(business_id) or public.is_admin())
  with check (public.owns_business(business_id) or public.is_admin());
create policy "locations_delete_own_or_admin" on public.business_locations
  for delete to authenticated using (public.owns_business(business_id) or public.is_admin());

create policy "members_select" on public.business_members
  for select to authenticated
  using (user_id = auth.uid() or public.owns_business(business_id) or public.is_admin());
create policy "members_manage_owner_or_admin" on public.business_members
  for all to authenticated
  using (public.is_business_owner(business_id) or public.is_admin())
  with check (public.is_business_owner(business_id) or public.is_admin());