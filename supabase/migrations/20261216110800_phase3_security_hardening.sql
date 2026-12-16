-- Phase 3 security hardening.
-- Payment status and moderation status must never be owner-controlled.

drop policy if exists "sub_owner_or_admin" on public.subscriptions;

create policy "subscriptions_owner_read"
on public.subscriptions for select to authenticated
using (owner_id = auth.uid() or public.is_admin());

create policy "subscriptions_owner_insert_pending"
on public.subscriptions for insert to authenticated
with check (
  owner_id = auth.uid()
  and status = 'pending_payment'
  and payment_status = 'unpaid'
  and amount_paid = 0
  and exists (
    select 1 from public.business_plans p
    where p.id = subscriptions.plan_id
      and p.is_active = true
      and p.price_amount = subscriptions.amount_snapshot
      and p.country_code = subscriptions.country_code
      and p.currency_code = subscriptions.currency_code
  )
);

revoke update, delete on public.subscriptions from authenticated;
grant select, insert on public.subscriptions to authenticated;

drop policy if exists "subloc_owner_or_admin" on public.subscription_locations;

create policy "subscription_locations_owner_read"
on public.subscription_locations for select to authenticated
using (
  exists (
    select 1 from public.subscriptions s
    where s.id = subscription_id
      and (s.owner_id = auth.uid() or public.is_admin())
  )
);

create policy "subscription_locations_owner_insert"
on public.subscription_locations for insert to authenticated
with check (
  exists (
    select 1
    from public.subscriptions s
    join public.business_locations bl on bl.id = subscription_locations.business_location_id
    join public.businesses b on b.id = bl.business_id
    where s.id = subscription_locations.subscription_id
      and s.owner_id = auth.uid()
      and s.status = 'pending_payment'
      and b.owner_id = auth.uid()
  )
);

revoke update, delete on public.subscription_locations from authenticated;
grant select, insert on public.subscription_locations to authenticated;

drop policy if exists "renewal_owner_or_admin" on public.renewal_notifications;

create policy "renewal_owner_read"
on public.renewal_notifications for select to authenticated
using (
  exists (
    select 1 from public.subscriptions s
    where s.id = subscription_id
      and (s.owner_id = auth.uid() or public.is_admin())
  )
);

revoke insert, update, delete on public.renewal_notifications from authenticated;
grant select on public.renewal_notifications to authenticated;

drop policy if exists "events_insert_own" on public.events;

create policy "events_insert_own"
on public.events for insert to authenticated
with check (
  organizer_id = auth.uid()
  and moderation_status = 'pending_review'
  and is_featured = false
  and exists (
    select 1
    from public.business_locations bl
    join public.businesses b on b.id = bl.business_id
    where bl.id = host_business_location_id
      and b.owner_id = auth.uid()
      and bl.moderation_status = 'approved'
      and b.moderation_status = 'approved'
  )
);

drop policy if exists "events_update_own" on public.events;

create policy "events_update_own_content"
on public.events for update to authenticated
using (organizer_id = auth.uid() and moderation_status = 'pending_review')
with check (organizer_id = auth.uid() and moderation_status = 'pending_review');

revoke insert, update on public.events from authenticated;

grant insert (
  slug, organizer_id, host_business_location_id, category_id, name,
  description, image_url, video_url, venue_name, address_line1,
  city, state_region, country_code, latitude, longitude,
  starts_at, ends_at, ticket_url, registration_url,
  organizer_name, organizer_contact
) on public.events to authenticated;

grant update (
  category_id, name, description, image_url, video_url,
  venue_name, address_line1, city, state_region, country_code,
  latitude, longitude, starts_at, ends_at, ticket_url,
  registration_url, organizer_name, organizer_contact
) on public.events to authenticated;

drop policy if exists "promos_organizer_or_admin" on public.event_promotions;

create policy "event_promotions_owner_read"
on public.event_promotions for select to authenticated
using (organizer_id = auth.uid() or public.is_admin());

revoke insert, update, delete on public.event_promotions from authenticated;
grant select on public.event_promotions to authenticated;

revoke insert, update, delete on public.subscription_history from authenticated;
grant select on public.subscription_history to authenticated;