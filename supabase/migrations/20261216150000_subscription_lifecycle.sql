CREATE TABLE IF NOT EXISTS public.subscription_renewal_queue (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subscription_id uuid NOT NULL REFERENCES public.subscriptions(id) ON DELETE CASCADE,
  window_days integer NOT NULL CHECK (window_days IN (30, 14, 7, 1)),
  scheduled_for timestamptz NOT NULL,
  delivered_at timestamptz,
  attempts integer NOT NULL DEFAULT 0,
  last_error text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (subscription_id, window_days)
);

ALTER TABLE public.subscription_renewal_queue ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owners can view renewal reminders" ON public.subscription_renewal_queue;

CREATE POLICY "Owners can view renewal reminders"
ON public.subscription_renewal_queue
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.subscriptions s
    WHERE s.id = subscription_id
      AND s.owner_id = (SELECT auth.uid())
  )
);

GRANT SELECT ON public.subscription_renewal_queue TO authenticated;
GRANT ALL ON public.subscription_renewal_queue TO service_role;

CREATE OR REPLACE FUNCTION public.process_subscription_lifecycle()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_expired integer := 0;
  v_queued integer := 0;
BEGIN
  WITH expiring AS (
    SELECT s.id, s.status AS previous_status
    FROM public.subscriptions s
    WHERE s.status IN ('active', 'trial', 'past_due')
      AND s.expires_at IS NOT NULL
      AND s.expires_at <= now()
    FOR UPDATE
  ),
  changed AS (
    UPDATE public.subscriptions s
    SET status = 'expired',
        updated_at = now()
    FROM expiring e
    WHERE s.id = e.id
    RETURNING s.id
  ),
  history AS (
    INSERT INTO public.subscription_history (
      subscription_id,
      previous_status,
      new_status,
      reason
    )
    SELECT
      e.id,
      e.previous_status,
      'expired',
      'Subscription expiry lifecycle'
    FROM expiring e
    INNER JOIN changed c ON c.id = e.id
    RETURNING id
  )
  SELECT count(*)::integer INTO v_expired FROM history;

  WITH reminder_windows(window_days) AS (
    VALUES (30), (14), (7), (1)
  ),
  due AS (
    SELECT
      s.id AS subscription_id,
      w.window_days,
      s.expires_at - make_interval(days => w.window_days) AS scheduled_for
    FROM public.subscriptions s
    CROSS JOIN reminder_windows w
    WHERE s.status IN ('active', 'trial')
      AND s.expires_at IS NOT NULL
      AND s.expires_at > now()
      AND now() >= s.expires_at - make_interval(days => w.window_days)
  )
  INSERT INTO public.subscription_renewal_queue (
    subscription_id,
    window_days,
    scheduled_for
  )
  SELECT subscription_id, window_days, scheduled_for
  FROM due
  ON CONFLICT (subscription_id, window_days) DO NOTHING;

  GET DIAGNOSTICS v_queued = ROW_COUNT;

  RETURN jsonb_build_object(
    'expired_count', v_expired,
    'reminders_queued', v_queued,
    'processed_at', now()
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.process_subscription_lifecycle() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.process_subscription_lifecycle() FROM anon;
REVOKE ALL ON FUNCTION public.process_subscription_lifecycle() FROM authenticated;
GRANT EXECUTE ON FUNCTION public.process_subscription_lifecycle() TO service_role;