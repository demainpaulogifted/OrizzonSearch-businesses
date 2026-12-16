-- Phase 4: enforce the configured entitlement value.
-- Only an explicit JSON boolean true grants access.
-- Missing keys, false, null, and other values do not grant access.

create or replace function public.location_has_entitlement(
  loc_id uuid,
  entitlement_key text
)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select exists (
    select 1
    from public.subscription_locations sl
    join public.subscriptions s
      on s.id = sl.subscription_id
    join public.business_plans p
      on p.id = s.plan_id
    join public.plan_entitlements pe
      on pe.plan_id = p.id
    where sl.business_location_id = loc_id
      and s.status in ('active', 'trial')
      and (s.expires_at is null or s.expires_at > now())
      and pe.key = entitlement_key
      and pe.value = 'true'::jsonb
  );
$$;

grant execute on function public.location_has_entitlement(uuid, text)
to authenticated;

comment on function public.location_has_entitlement(uuid, text)
is 'Returns true only when an active, unexpired subscription has the requested entitlement explicitly enabled with JSON boolean true.';