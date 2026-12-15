-- Phase 2: submission wizard draft persistence.
create table public.submission_drafts (
  id uuid primary key,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  unique (owner_id, id)
);
alter table public.submission_drafts enable row level security;
create policy "drafts_own" on public.submission_drafts
  for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());