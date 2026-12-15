-- Phase 1: storage bucket. Phase 2 refines paths to business-scoped folders + WebP pipeline.
insert into storage.buckets (id, name, public)
values ('business-media', 'business-media', true)
on conflict (id) do nothing;

create policy "business_media_public_read" on storage.objects
  for select to anon, authenticated using (bucket_id = 'business-media');

create policy "business_media_owner_insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'business-media' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "business_media_owner_update" on storage.objects
  for update to authenticated
  using (bucket_id = 'business-media' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "business_media_owner_delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'business-media' and (storage.foldername(name))[1] = auth.uid()::text);