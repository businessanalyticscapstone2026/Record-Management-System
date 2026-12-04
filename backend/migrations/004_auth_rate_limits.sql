-- ============================================================
-- MIGRATION: Persistent authentication rate limits
-- Run once in the Supabase SQL Editor before deploying the
-- corresponding authRoutes.js changes.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.auth_rate_limits (
  key_hash TEXT PRIMARY KEY,
  window_started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  request_count INTEGER NOT NULL DEFAULT 0 CHECK (request_count >= 0),
  blocked_until TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_auth_rate_limits_blocked_until
  ON public.auth_rate_limits (blocked_until);

ALTER TABLE public.auth_rate_limits ENABLE ROW LEVEL SECURITY;

-- No direct client access. The backend uses its service-role client.
DROP POLICY IF EXISTS "No direct client access" ON public.auth_rate_limits;
CREATE POLICY "No direct client access"
  ON public.auth_rate_limits
  FOR ALL
  USING (false)
  WITH CHECK (false);

CREATE OR REPLACE FUNCTION public.consume_auth_rate_limit(
  p_key_hash TEXT,
  p_limit INTEGER,
  p_window_seconds INTEGER,
  p_block_seconds INTEGER
)
RETURNS TABLE (
  allowed BOOLEAN,
  retry_after_seconds INTEGER,
  request_count INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now TIMESTAMPTZ := NOW();
  v_row public.auth_rate_limits%ROWTYPE;
BEGIN
  IF p_key_hash IS NULL OR length(p_key_hash) <> 64
     OR p_limit < 1 OR p_window_seconds < 1 OR p_block_seconds < 1 THEN
    RAISE EXCEPTION 'Invalid rate-limit parameters';
  END IF;

  INSERT INTO public.auth_rate_limits
    (key_hash, window_started_at, request_count, blocked_until)
  -- Start new counters at zero because the UPDATE below counts this request.
  -- This keeps the database-backed limiter consistent with the in-memory fallback.
  VALUES
    (p_key_hash, v_now, 0, NULL)
  ON CONFLICT (key_hash) DO NOTHING;

  SELECT * INTO v_row
  FROM public.auth_rate_limits
  WHERE key_hash = p_key_hash
  FOR UPDATE;

  IF v_row.blocked_until IS NOT NULL AND v_row.blocked_until > v_now THEN
    RETURN QUERY SELECT FALSE,
      GREATEST(1, CEIL(EXTRACT(EPOCH FROM (v_row.blocked_until - v_now)))::INTEGER),
      v_row.request_count;
    RETURN;
  END IF;

  IF v_row.window_started_at + make_interval(secs => p_window_seconds) <= v_now
     OR (v_row.blocked_until IS NOT NULL AND v_row.blocked_until <= v_now) THEN
    UPDATE public.auth_rate_limits
    SET window_started_at = v_now,
        request_count = 1,
        blocked_until = NULL
    WHERE key_hash = p_key_hash
    RETURNING * INTO v_row;
  ELSE
    UPDATE public.auth_rate_limits
    SET request_count = request_count + 1,
        blocked_until = CASE
          WHEN request_count + 1 > p_limit
          THEN v_now + make_interval(secs => p_block_seconds)
          ELSE NULL
        END
    WHERE key_hash = p_key_hash
    RETURNING * INTO v_row;
  END IF;

  RETURN QUERY SELECT
    (v_row.request_count <= p_limit),
    CASE
      WHEN v_row.blocked_until IS NOT NULL
      THEN GREATEST(1, CEIL(EXTRACT(EPOCH FROM (v_row.blocked_until - v_now)))::INTEGER)
      ELSE 0
    END,
    v_row.request_count;
END;
$$;

CREATE OR REPLACE FUNCTION public.clear_auth_rate_limit(p_key_hash TEXT)
RETURNS VOID
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  DELETE FROM public.auth_rate_limits WHERE key_hash = p_key_hash;
$$;

REVOKE ALL ON FUNCTION public.consume_auth_rate_limit(TEXT, INTEGER, INTEGER, INTEGER) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.clear_auth_rate_limit(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.consume_auth_rate_limit(TEXT, INTEGER, INTEGER, INTEGER) TO service_role;
GRANT EXECUTE ON FUNCTION public.clear_auth_rate_limit(TEXT) TO service_role;

-- Remove expired rate-limit rows periodically; safe to run manually as needed.
