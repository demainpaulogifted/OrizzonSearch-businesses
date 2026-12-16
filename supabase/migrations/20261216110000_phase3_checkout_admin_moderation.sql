-- Phase 3 completion: admin-controlled plan prices, immutable checkout snapshots,
-- verified Flutterwave subscription activation, safe upgrades/renewals and event moderation.
begin;

alter table public.business_plans
  add constraint business_plans_tier_country_currency_key unique (tier, country_code, currency_code);

-- The old Nigerian seed amounts are not production pricing. Disable them until an admin
-- enters and activates the approved country/currency prices in /admin/pricing.
update public.business_plans set price_amount = 0, is_active = false;
alter table public.subscriptions
  add column if not exists plan_snapshot jsonb not null default '{}'::jsonb;
alter table public.transactions
  add column if not exists subscription_id uuid references public.subscriptions(id) on delete set null;
create index if not exists transactions_subscription_idx on public.transactions(subscription_id, payment_status);
alter table public.events
  add column if not exists rejection_reason text,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists reviewed_at timestamptz;

-- Remove legacy plan policies and make pricing writable by admins only.
drop policy if exists plans_admin_write on public.business_plans;
drop policy if exists business_plans_admin_write on public.business_plans;
create policy business_plans_admin_write on public.business_plans for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));
drop policy if exists entitlements_admin_write on public.plan_entitlements;
drop policy if exists plan_entitlements_admin_write on public.plan_entitlements;
create policy plan_entitlements_admin_write on public.plan_entitlements for all to authenticated
  using (public.has_permission('pricing.manage')) with check (public.has_permission('pricing.manage'));

create or replace function public.copy_plan_tier_entitlements()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into public.plan_entitlements(plan_id, key, value)
  select new.id, source.key, source.value
  from public.business_plans template
  join public.plan_entitlements source on source.plan_id = template.id
  where template.tier = new.tier and template.country_code = 'NG' and template.id <> new.id
  on conflict (plan_id, key) do nothing;
  return new;
end;
$$;
drop trigger if exists business_plans_copy_entitlements on public.business_plans;
create trigger business_plans_copy_entitlements after insert on public.business_plans
  for each row execute function public.copy_plan_tier_entitlements();

-- Merchants can read subscriptions and create pending checkout rows only.
-- Payment/activation/expiry/history fields cannot be changed directly by a merchant.
drop policy if exists sub_owner_or_admin on public.subscriptions;
drop policy if exists subscriptions_select_owner on public.subscriptions;
drop policy if exists subscriptions_insert_pending_owner on public.subscriptions;
drop policy if exists subscriptions_admin_manage on public.subscriptions;
create policy subscriptions_select_owner on public.subscriptions for select to authenticated
  using (owner_id = auth.uid() or public.has_permission('finance.manage'));
create policy subscriptions_admin_manage on public.subscriptions for all to authenticated
  using (public.has_permission('finance.manage')) with check (public.has_permission('finance.manage'));
revoke insert, update, delete on public.subscriptions from authenticated;

drop policy if exists subloc_owner_or_admin on public.subscription_locations;
drop policy if exists subscription_locations_select_owner on public.subscription_locations;
drop policy if exists subscription_locations_insert_pending_owner on public.subscription_locations;
drop policy if exists subscription_locations_admin_manage on public.subscription_locations;
create policy subscription_locations_select_owner on public.subscription_locations for select to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id and (s.owner_id = auth.uid() or public.has_permission('finance.manage'))));
create policy subscription_locations_admin_manage on public.subscription_locations for all to authenticated
  using (public.has_permission('finance.manage')) with check (public.has_permission('finance.manage'));
revoke insert, update, delete on public.subscription_locations from authenticated;

drop policy if exists subhist_owner_or_admin on public.subscription_history;
create policy subscription_history_select_owner on public.subscription_history for select to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id and (s.owner_id = auth.uid() or public.has_permission('finance.manage'))));
drop policy if exists renewal_owner_or_admin on public.renewal_notifications;
create policy renewal_notifications_select_owner on public.renewal_notifications for select to authenticated
  using (exists (select 1 from public.subscriptions s where s.id = subscription_id and (s.owner_id = auth.uid() or public.has_permission('finance.manage'))));
create policy renewal_notifications_admin_manage on public.renewal_notifications for all to authenticated
  using (public.has_permission('finance.manage')) with check (public.has_permission('finance.manage'));

-- A merchant must never approve their own event by changing moderation_status.
drop policy if exists events_update_own on public.events;
drop policy if exists events_admin_update on public.events;
create policy events_admin_update on public.events for update to authenticated
  using (public.has_permission('events.moderate')) with check (public.has_permission('events.moderate'));
drop policy if exists events_insert_own on public.events;
create policy events_insert_own on public.events for insert to authenticated
  with check (organizer_id = auth.uid() and moderation_status = 'pending_review' and is_featured = false and exists (
    select 1 from public.business_locations bl join public.businesses b on b.id = bl.business_id
    where bl.id = host_business_location_id and b.owner_id = auth.uid()
      and bl.moderation_status = 'approved' and b.moderation_status = 'approved'
  ));

-- Subscription payment rows can only be created by trusted server code. Listing-fee and
-- other existing merchant transaction inserts remain available.
drop policy if exists "Users can create own transactions" on public.transactions;
create policy "Users can create own transactions" on public.transactions for insert to authenticated
  with check (user_id = auth.uid() and transaction_type not in ('subscription','upgrade'));

-- Called only by the service-role callback/webhook after Flutterwave verify succeeds.
-- Transaction verification, activation and replacement expiry happen atomically.
create or replace function public.finalize_subscription_payment(
  p_transaction_id uuid, p_flutterwave_transaction_id text, p_tx_ref text, p_amount numeric, p_currency text
) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_tx public.transactions%rowtype;
  v_sub public.subscriptions%rowtype;
  v_old record;
  v_replaced public.subscriptions%rowtype;
  v_duration integer;
  v_starts timestamptz;
  v_base_end timestamptz;
  v_expires timestamptz;
begin
  select * into v_tx from public.transactions where id = p_transaction_id for update;
  if not found then raise exception 'Transaction not found'; end if;
  if v_tx.payment_status = 'successful' then
    return jsonb_build_object('success', true, 'already_processed', true, 'subscription_id', v_tx.subscription_id);
  end if;
  if v_tx.payment_status <> 'pending' then raise exception 'Transaction is not pending'; end if;
  if v_tx.transaction_type not in ('subscription','upgrade') or v_tx.subscription_id is null then raise exception 'Not a subscription payment'; end if;
  if v_tx.gateway_transaction_id is distinct from p_tx_ref then raise exception 'Flutterwave reference mismatch'; end if;
  if upper(v_tx.currency) <> upper(p_currency) or round(v_tx.amount, 2) <> round(p_amount, 2) then raise exception 'Verified amount or currency mismatch'; end if;
  if not exists (select 1 from public.payment_gateways g where g.id = v_tx.gateway_id and g.provider = 'flutterwave') then raise exception 'Flutterwave gateway mismatch'; end if;

  select * into v_sub from public.subscriptions where id = v_tx.subscription_id for update;
  if not found or v_sub.owner_id <> v_tx.user_id then raise exception 'Subscription owner mismatch'; end if;
  if v_sub.status <> 'pending_payment' or v_sub.payment_status <> 'unpaid' then raise exception 'Subscription is not awaiting payment'; end if;
  if round(v_tx.amount, 2) <> round(v_sub.amount_snapshot, 2) or upper(v_tx.currency) <> upper(v_sub.currency_code) then
    raise exception 'Transaction does not match the immutable subscription price snapshot';
  end if;
  if round(coalesce((v_sub.plan_snapshot->>'price_amount')::numeric, -1), 2) <> round(v_sub.amount_snapshot, 2) then
    raise exception 'Subscription price snapshot is invalid';
  end if;

  v_duration := greatest(0, coalesce((v_sub.plan_snapshot->>'duration_days')::integer, 0));
  v_starts := now();
  v_base_end := now();
  if nullif(v_sub.plan_snapshot->>'replaced_subscription_id', '') is not null then
    select * into v_replaced from public.subscriptions
      where id = (v_sub.plan_snapshot->>'replaced_subscription_id')::uuid
        and owner_id = v_sub.owner_id for update;
    if not found then raise exception 'Renewal or upgrade source subscription not found'; end if;
    -- A same-plan renewal extends from the current expiry instead of discarding paid days.
    if v_replaced.plan_id = v_sub.plan_id and v_replaced.expires_at > now() then
      v_base_end := v_replaced.expires_at;
    end if;
  end if;
  v_expires := case when v_duration > 0 then v_base_end + make_interval(days => v_duration) else null end;

  -- Do not expire/replace any active plan until the replacement payment is verified.
  for v_old in
    select s.id, s.status from public.subscriptions s
    where s.id <> v_sub.id and s.owner_id = v_sub.owner_id and s.status in ('active','trial')
      and exists (
        select 1 from public.subscription_locations old_loc
        join public.subscription_locations new_loc on new_loc.business_location_id = old_loc.business_location_id
        where old_loc.subscription_id = s.id and new_loc.subscription_id = v_sub.id
      )
      and not exists (
        select 1 from public.subscription_locations old_loc
        where old_loc.subscription_id = s.id
          and not exists (select 1 from public.subscription_locations new_loc
            where new_loc.subscription_id = v_sub.id
              and new_loc.business_location_id = old_loc.business_location_id)
      )
    for update
  loop
    insert into public.subscription_history(subscription_id, previous_status, new_status, reason)
    values (v_old.id, v_old.status, 'expired', 'Replaced after verified Flutterwave payment');
    update public.subscriptions set status = 'expired', updated_at = now()
      where id = v_old.id and status in ('active','trial');
  end loop;

  update public.transactions set payment_status = 'successful',
    metadata = coalesce(metadata, '{}'::jsonb) || jsonb_build_object('flutterwave_transaction_id', p_flutterwave_transaction_id, 'verified_at', now()),
    updated_at = now() where id = v_tx.id;
  update public.subscriptions set payment_status = 'paid', status = 'active', amount_paid = v_tx.amount,
    starts_at = v_starts, renews_at = v_expires, expires_at = v_expires, gateway = 'flutterwave',
    external_transaction_id = p_tx_ref, updated_at = now() where id = v_sub.id;
  insert into public.subscription_history(subscription_id, previous_status, new_status, reason)
    values (v_sub.id, 'pending_payment', 'active', 'Flutterwave payment verified');
  return jsonb_build_object('success', true, 'subscription_id', v_sub.id, 'expires_at', v_expires);
end;
$$;
revoke all on function public.finalize_subscription_payment(uuid,text,text,numeric,text) from public, anon, authenticated;
grant execute on function public.finalize_subscription_payment(uuid,text,text,numeric,text) to service_role;
commit;