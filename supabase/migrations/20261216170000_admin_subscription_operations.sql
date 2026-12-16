CREATE OR REPLACE FUNCTION public.admin_transition_subscription(
  p_subscription_id uuid,
  p_action text,
  p_reason text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_sub public.subscriptions%rowtype;
  v_new_status public.subscription_status;
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.has_permission('finance.manage') THEN
    RAISE EXCEPTION 'Not authorized to manage subscriptions';
  END IF;

  IF length(trim(coalesce(p_reason, ''))) < 5
     OR length(trim(coalesce(p_reason, ''))) > 1000 THEN
    RAISE EXCEPTION 'A reason between 5 and 1000 characters is required';
  END IF;

  SELECT *
  INTO v_sub
  FROM public.subscriptions
  WHERE id = p_subscription_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Subscription not found';
  END IF;

  IF p_action = 'suspend' THEN
    IF v_sub.status NOT IN ('active', 'trial', 'past_due') THEN
      RAISE EXCEPTION 'Only active, trial or past-due subscriptions can be suspended';
    END IF;
    v_new_status := 'suspended'::public.subscription_status;

  ELSIF p_action = 'reactivate' THEN
    IF v_sub.status <> 'suspended'
       OR v_sub.payment_status <> 'paid'
       OR (v_sub.expires_at IS NOT NULL AND v_sub.expires_at <= now()) THEN
      RAISE EXCEPTION 'Only paid, unexpired suspended subscriptions can be reactivated';
    END IF;
    v_new_status := 'active'::public.subscription_status;

  ELSIF p_action = 'cancel' THEN
    IF v_sub.status NOT IN ('pending_payment', 'active', 'trial', 'past_due', 'suspended') THEN
      RAISE EXCEPTION 'This subscription cannot be cancelled from its current status';
    END IF;
    v_new_status := 'cancelled'::public.subscription_status;

  ELSE
    RAISE EXCEPTION 'Unsupported subscription action';
  END IF;

  UPDATE public.subscriptions
  SET status = v_new_status,
      updated_at = now()
  WHERE id = p_subscription_id;

  INSERT INTO public.subscription_history (
    subscription_id,
    previous_status,
    new_status,
    reason
  )
  VALUES (
    p_subscription_id,
    v_sub.status,
    v_new_status,
    trim(p_reason)
  );

  RETURN jsonb_build_object(
    'success', true,
    'subscription_id', p_subscription_id,
    'previous_status', v_sub.status,
    'new_status', v_new_status
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_transition_subscription(uuid, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_transition_subscription(uuid, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_transition_subscription(uuid, text, text) TO authenticated;
