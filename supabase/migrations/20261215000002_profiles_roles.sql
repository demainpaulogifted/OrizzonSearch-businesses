-- Phase 1: profiles, roles, permissions (one auth system for the whole platform)
create type public.app_role as enum (
  'customer','business_owner','super_admin','finance_admin',
  'business_moderator','event_moderator','support_admin','content_admin'
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  avatar_url text,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

create table public.user_roles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role public.app_role not null,
  granted_by uuid references public.profiles(id),
  granted_at timestamptz not null default now(),
  primary key (user_id, role)
);
create index user_roles_role_idx on public.user_roles(role);

create table public.permissions (
  key text primary key,
  description text
);
create table public.role_permissions (
  role public.app_role not null,
  permission_key text not null references public.permissions(key) on delete cascade,
  primary key (role, permission_key)
);

insert into public.permissions (key, description) values
  ('admin.access','Access the admin workspace'),
  ('business.moderate','Approve/reject/suspend business listings'),
  ('business.verify','Manage business verification'),
  ('events.moderate','Approve/reject events'),
  ('promotions.moderate','Moderate event promotion campaigns'),
  ('ads.manage','Manage advertising campaigns'),
  ('pricing.manage','Manage plans, prices and discounts'),
  ('finance.manage','View financial reports'),
  ('payments.manage','Configure payment gateways'),
  ('refunds.manage','Issue refunds'),
  ('users.manage','Manage users and roles'),
  ('support.access','Limited support access to accounts'),
  ('content.moderate','Moderate content'),
  ('categories.manage','Manage categories'),
  ('settings.manage','Manage platform/country settings'),
  ('audit.read','Read audit logs'),
  ('analytics.read','Read platform analytics');

insert into public.role_permissions (role, permission_key) values
  ('super_admin','admin.access'),
  ('finance_admin','admin.access'),('finance_admin','pricing.manage'),('finance_admin','finance.manage'),
  ('finance_admin','payments.manage'),('finance_admin','refunds.manage'),('finance_admin','analytics.read'),('finance_admin','audit.read'),
  ('business_moderator','admin.access'),('business_moderator','business.moderate'),('business_moderator','business.verify'),('business_moderator','analytics.read'),
  ('event_moderator','admin.access'),('event_moderator','events.moderate'),('event_moderator','promotions.moderate'),('event_moderator','analytics.read'),
  ('support_admin','admin.access'),('support_admin','support.access'),
  ('content_admin','admin.access'),('content_admin','content.moderate'),('content_admin','categories.manage');

create or replace function public.has_role(check_role public.app_role)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles ur
    where ur.user_id = auth.uid() and ur.role = check_role
  );
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles ur
    where ur.user_id = auth.uid()
      and ur.role in ('super_admin','finance_admin','business_moderator','event_moderator','support_admin','content_admin')
  );
$$;

create or replace function public.has_permission(check_key text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select public.has_role('super_admin') or exists (
    select 1 from public.user_roles ur
    join public.role_permissions rp on rp.role = ur.role
    where ur.user_id = auth.uid() and rp.permission_key = check_key
  );
$$;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, avatar_url)
  values (
    new.id,
    lower(new.email),
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name'),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;
  insert into public.user_roles (user_id, role) values (new.id, 'customer')
  on conflict do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.permissions enable row level security;
alter table public.role_permissions enable row level security;

create policy "profiles_select_own_or_admin" on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_admin());
create policy "profiles_update_own" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

revoke update on public.profiles from authenticated;
grant update (full_name, phone, avatar_url) on public.profiles to authenticated;

create policy "user_roles_select_own_or_admin" on public.user_roles
  for select to authenticated using (user_id = auth.uid() or public.is_admin());

create policy "permissions_read" on public.permissions for select to authenticated using (true);
create policy "role_permissions_read" on public.role_permissions for select to authenticated using (true);