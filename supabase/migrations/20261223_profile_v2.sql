-- Profile V2: additive, idempotent. Run in Supabase SQL Editor.
alter table public.businesses add column if not exists whatsapp text;
alter table public.businesses add column if not exists founded_year integer;
alter table public.businesses add column if not exists highlights text[] not null default '{}';
alter table public.reviews add column if not exists owner_reply text;
alter table public.reviews add column if not exists owner_replied_at timestamptz;