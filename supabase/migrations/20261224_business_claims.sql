-- Business claims: pending -> admin review -> approved/rejected. Claiming is NOT verification.
create table if not exists public.business_claims (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  claimant_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','manager','authorized_rep')),
  contact_name text not null,
  contact_email text not null,
  contact_phone text,
  proof text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  admin_notes text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id)
);
create index if not exists business_claims_business_idx on public.business_claims(business_id);
create index if not exists business_claims_status_idx on public.business_claims(status);
create unique index if not exists business_claims_one_pending_per_user
  on public.business_claims(business_id, claimant_id) where status = 'pending';

alter table public.business_claims enable row level security;
drop policy if exists "claims_insert_own" on public.business_claims;
create policy "claims_insert_own" on public.business_claims
  for insert to authenticated with check (claimant_id = auth.uid());
drop policy if exists "claims_select_own" on public.business_claims;
create policy "claims_select_own" on public.business_claims
  for select to authenticated using (claimant_id = auth.uid());