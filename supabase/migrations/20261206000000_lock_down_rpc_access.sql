-- Security sweep 2026-12-06 (Trendnable): close anon and cross-user access.

-- 1. claim_spark_reward: anyone (even logged out) could spend or, with a
--    negative cost, mint Sparks for any user id. Same signature, so the app's
--    call in lib/api.ts (redeemReward) keeps working for the signed-in user.
CREATE OR REPLACE FUNCTION "public"."claim_spark_reward"("p_user_id" "uuid", "p_reward_type" "text", "p_cost" integer) RETURNS "jsonb"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_enabled     text;
  v_new_balance integer;
  v_updated     integer;
  v_has_badge   boolean;
  v_is_premium  boolean;
BEGIN
  -- Security sweep 2026-12-06: callers may only spend their own Sparks, and
  -- the cost must be positive (a negative cost used to add Sparks).
  -- The service role (Edge Functions) keeps full access.
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    IF auth.uid() IS NULL OR p_user_id IS DISTINCT FROM auth.uid() THEN
      RETURN jsonb_build_object('ok', false, 'error', 'not_allowed');
    END IF;
  END IF;
  IF p_cost IS NULL OR p_cost <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_cost');
  END IF;
  -- Premium accounts cannot redeem Sparks
  SELECT is_premium INTO v_is_premium FROM users WHERE id = p_user_id;
  IF coalesce(v_is_premium, false) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'premium_user');
  END IF;

  -- Server-side gate for disabled tiers
  IF p_reward_type = 'feature_unlock' THEN
    SELECT value INTO v_enabled FROM app_config WHERE key = 'reward_tier_100_enabled';
    IF coalesce(v_enabled, 'false') <> 'true' THEN
      RETURN jsonb_build_object('ok', false, 'error', 'This reward is not yet available');
    END IF;
  END IF;

  -- Badge tier: idempotency check before deducting
  IF p_reward_type = 'badge' THEN
    SELECT value INTO v_enabled FROM app_config WHERE key = 'reward_tier_250_enabled';
    IF coalesce(v_enabled, 'false') <> 'true' THEN
      RETURN jsonb_build_object('ok', false, 'error', 'This reward is not yet available');
    END IF;

    SELECT EXISTS (
      SELECT 1 FROM user_badges
      WHERE user_id = p_user_id AND badge_key = 'contributor'
    ) INTO v_has_badge;

    IF v_has_badge THEN
      RETURN jsonb_build_object('ok', false, 'error', 'already_owned');
    END IF;
  END IF;

  -- Atomic decrement: only fires if balance >= cost right now
  UPDATE users
  SET reward_units = reward_units - p_cost
  WHERE id = p_user_id
    AND reward_units >= p_cost
  RETURNING reward_units INTO v_new_balance;

  GET DIAGNOSTICS v_updated = ROW_COUNT;

  IF v_updated = 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough sparks');
  END IF;

  -- Badge grant: same transaction as the deduction
  IF p_reward_type = 'badge' THEN
    INSERT INTO user_badges(user_id, badge_key)
    VALUES (p_user_id, 'contributor')
    ON CONFLICT DO NOTHING;
  END IF;

  RETURN jsonb_build_object('ok', true, 'new_balance', v_new_balance);
END;
$$;

revoke execute on function public.claim_spark_reward(uuid, text, integer) from public, anon;
grant execute on function public.claim_spark_reward(uuid, text, integer) to authenticated, service_role;

-- 2. get_eligible_pulse_users lists user ids. Only the collection-pulse Edge
--    Function calls it, with the service role key.
revoke execute on function public.get_eligible_pulse_users() from public, anon, authenticated;
grant execute on function public.get_eligible_pulse_users() to service_role;

-- 3. handle_new_auth_user is a trigger function: no API access needed.
revoke execute on function public.handle_new_auth_user() from public, anon, authenticated;
