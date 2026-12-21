-- Restore the already-live Customer & Booking Analytics RPC to source control.
-- Definition was read from the existing Supabase project; no live database was changed.
CREATE OR REPLACE FUNCTION public.admin_get_customer_booking_analytics(
  p_from timestamptz,
  p_to timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT public.admin_has_permission('reports') THEN
    RAISE EXCEPTION 'Not authorized' USING errcode='42501';
  END IF;

  IF p_from IS NULL OR p_to IS NULL OR p_to <= p_from
     OR p_to - p_from > interval '2 years' THEN
    RAISE EXCEPTION 'Invalid report date range' USING errcode='22023';
  END IF;

  WITH taxi AS (
    SELECT b.*,
      CASE
        WHEN lower(coalesce(b.booking_type,'')) LIKE '%shar%' THEN 'sharing'
        WHEN lower(coalesce(b.booking_type,'')) LIKE '%local%' THEN 'local'
        WHEN lower(coalesce(b.booking_type,'')) LIKE '%outstation%'
          OR lower(coalesce(b.booking_type,'')) LIKE '%personal%' THEN 'outstation'
        ELSE 'other'
      END AS report_type
    FROM public.bookings b
    WHERE b.created_at >= p_from AND b.created_at < p_to
  ),
  hotels AS (
    SELECT h.* FROM public.hotel_bookings h
    WHERE h.created_at >= p_from AND h.created_at < p_to
  ),
  customers AS (
    SELECT customer_id AS id FROM taxi WHERE customer_id IS NOT NULL
    UNION
    SELECT customer_id AS id FROM hotels WHERE customer_id IS NOT NULL
  )
  SELECT jsonb_build_object(
    'from', p_from,
    'to', p_to,
    'new_customers', (
      SELECT count(*) FROM public.profiles p
      WHERE p.created_at >= p_from AND p.created_at < p_to
        AND EXISTS (
          SELECT 1 FROM public.user_roles ur
          WHERE ur.user_id = p.id AND ur.role = 'customer'
        )
    ),
    'new_profiles_without_customer_role', (
      SELECT count(*) FROM public.profiles p
      WHERE p.created_at >= p_from AND p.created_at < p_to
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles ur
          WHERE ur.user_id = p.id AND ur.role = 'customer'
        )
    ),
    'unique_booking_customers', (SELECT count(*) FROM customers),
    'taxi_total', (SELECT count(*) FROM taxi),
    'taxi_local', (SELECT count(*) FROM taxi WHERE report_type='local'),
    'taxi_outstation', (SELECT count(*) FROM taxi WHERE report_type='outstation'),
    'taxi_sharing', (SELECT count(*) FROM taxi WHERE report_type='sharing'),
    'taxi_other', (SELECT count(*) FROM taxi WHERE report_type='other'),
    'hotel_total', (SELECT count(*) FROM hotels),
    'taxi_status', (
      SELECT coalesce(jsonb_object_agg(status,n),'{}'::jsonb)
      FROM (
        SELECT coalesce(status,'unknown') AS status,count(*) AS n
        FROM taxi GROUP BY status
      ) s
    ),
    'hotel_status', (
      SELECT coalesce(jsonb_object_agg(status,n),'{}'::jsonb)
      FROM (
        SELECT coalesce(status,'unknown') AS status,count(*) AS n
        FROM hotels GROUP BY status
      ) s
    )
  ) INTO v_result;

  RETURN v_result;
END
$function$;

REVOKE ALL ON FUNCTION public.admin_get_customer_booking_analytics(timestamptz,timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_customer_booking_analytics(timestamptz,timestamptz) TO authenticated;
