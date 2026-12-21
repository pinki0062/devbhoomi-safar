-- Booking Managers need a scoped list of eligible drivers/vehicles for Char Dham assignment.
-- SECURITY DEFINER avoids broadening direct driver_profiles/vehicles RLS access.
-- Source-only until explicitly reviewed and approved for the staging database.

CREATE OR REPLACE FUNCTION public.admin_list_char_dham_eligible_drivers()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
DECLARE
  v_rows jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management' USING ERRCODE = '42501';
  END IF;

  SELECT coalesce(
    jsonb_agg(
      jsonb_build_object(
        'user_id', d.user_id,
        'verification_status', d.verification_status,
        'online', d.online,
        'profile', CASE WHEN p.id IS NULL THEN NULL
          ELSE jsonb_build_object('full_name', p.full_name) END,
        'vehicles', coalesce(v.vehicles, '[]'::jsonb)
      )
      ORDER BY p.full_name NULLS LAST, d.user_id
    ),
    '[]'::jsonb
  )
  INTO v_rows
  FROM public.driver_profiles d
  LEFT JOIN public.profiles p ON p.id = d.user_id
  LEFT JOIN LATERAL (
    SELECT jsonb_agg(
      jsonb_build_object(
        'id', vh.id,
        'driver_id', vh.driver_id,
        'category', vh.category,
        'make_model', vh.make_model,
        'registration_number', vh.registration_number,
        'seats', vh.seats,
        'active', vh.active,
        'verification_status', vh.verification_status
      )
      ORDER BY vh.registration_number NULLS LAST, vh.id
    ) AS vehicles
    FROM public.vehicles vh
    WHERE vh.driver_id = d.user_id
      AND vh.active = true
      AND lower(vh.verification_status) = 'approved'
  ) v ON true
  WHERE lower(d.verification_status) = 'approved'
    AND coalesce(jsonb_array_length(v.vehicles), 0) > 0;

  RETURN v_rows;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_char_dham_eligible_drivers() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_char_dham_eligible_drivers() TO authenticated;
