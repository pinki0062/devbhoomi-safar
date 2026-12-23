-- v421: Enforce approved vehicle-specific replacement authorization in Taxi acceptance.
-- Branch-only migration. Do NOT apply to Production without explicit approval.
-- Local dispatch candidate queue is patched separately after complete end-to-end review.
-- Until that patch is complete, replacement drivers cannot be offered local rides.

ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS registered_driver_id uuid REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS actual_driver_id uuid REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS actual_driver_snapshot jsonb;

CREATE OR REPLACE FUNCTION public.driver_is_authorized_vehicle_operator(
  p_driver_id uuid,
  p_vehicle_id uuid,
  p_at timestamptz DEFAULT now()
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id=p_vehicle_id AND v.active=true AND v.verification_status='approved'
      AND (
        v.driver_id=p_driver_id
        OR EXISTS (
          SELECT 1 FROM public.vehicle_driver_authorizations a
          JOIN public.vehicle_driver_change_requests r ON r.id=a.request_id
          JOIN public.driver_profiles dp ON dp.user_id=a.replacement_driver_id
          WHERE a.vehicle_id=v.id
            AND a.registered_driver_id=v.driver_id
            AND a.replacement_driver_id=p_driver_id
            AND a.revoked_at IS NULL
            AND a.insurance_conditions_verified=true
            AND a.starts_at<=p_at AND a.ends_at>p_at
            AND r.status='approved'
            AND dp.verification_status='approved'
            AND EXISTS (SELECT 1 FROM public.driver_documents d
              WHERE d.driver_id=p_driver_id AND d.document_type='license' AND d.review_status='approved')
            AND EXISTS (SELECT 1 FROM public.driver_documents d
              WHERE d.driver_id=p_driver_id AND d.document_type='identity' AND d.review_status='approved')
        )
      )
  );
$$;
REVOKE ALL ON FUNCTION public.driver_is_authorized_vehicle_operator(uuid,uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_is_authorized_vehicle_operator(uuid,uuid,timestamptz) TO authenticated;

-- Extend the existing acceptance function without changing its established fare,
-- schedule, service-area, subscription, or dispatch checks.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;

  v_old := '    IF v_quoted_driver_id IS DISTINCT FROM v_driver_id OR v_quoted_vehicle_id IS NULL THEN';
  v_new := '    IF v_quoted_vehicle_id IS NULL THEN';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Personal quote driver guard anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '      AND v.driver_id=v_driver_id' || chr(10) ||
    '      AND v.active=true';
  v_new := '      AND public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,v_scheduled_at)' || chr(10) ||
    '      AND v.active=true';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Personal vehicle operator guard anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '    SELECT v.id INTO v_vehicle_id' || chr(10) ||
    '    FROM public.vehicles v' || chr(10) ||
    '    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status=''approved''' || chr(10) ||
    '      AND (v_category IS NULL OR lower(v.category)=lower(v_category))';
  v_new := '    SELECT v.id INTO v_vehicle_id' || chr(10) ||
    '    FROM public.vehicles v' || chr(10) ||
    '    WHERE public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,v_scheduled_at)' || chr(10) ||
    '      AND v.active=true AND v.verification_status=''approved''' || chr(10) ||
    '      AND (v_category IS NULL OR lower(v.category)=lower(v_category))' || chr(10) ||
    '    ORDER BY v.created_at ASC LIMIT 1';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'General vehicle selection anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '  SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status=''accepted''' || chr(10) ||
    '  WHERE id=p_booking_id AND status=''pending'' AND driver_id IS NULL;';
  v_new := '  SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status=''accepted'',' || chr(10) ||
    '      registered_driver_id=(SELECT v.driver_id FROM public.vehicles v WHERE v.id=v_vehicle_id),' || chr(10) ||
    '      actual_driver_id=v_driver_id,' || chr(10) ||
    '      actual_driver_snapshot=(SELECT jsonb_build_object(''driver_id'',dp.user_id,''full_name'',coalesce(pr.full_name,dp.full_name,''''),''phone'',coalesce(pr.phone,dp.phone,''''),''vehicle_id'',v.id,''registration_number'',v.registration_number,''is_replacement'',v.driver_id<>v_driver_id)' || chr(10) ||
    '        FROM public.driver_profiles dp LEFT JOIN public.profiles pr ON pr.id=dp.user_id JOIN public.vehicles v ON v.id=v_vehicle_id WHERE dp.user_id=v_driver_id)' || chr(10) ||
    '  WHERE id=p_booking_id AND status=''pending'' AND driver_id IS NULL;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Booking assignment snapshot anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '''vehicle_id'',v_vehicle_id,''booking_type'',v_booking_type,';
  v_new := '''vehicle_id'',v_vehicle_id,''booking_type'',v_booking_type,' ||
    '''registered_driver_id'',(SELECT driver_id FROM public.vehicles WHERE id=v_vehicle_id),' ||
    '''actual_driver_id'',v_driver_id,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Acceptance event metadata anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- Driver ride status and OTP remain tied to bookings.driver_id, which is the
-- actual authenticated operator set at acceptance. Never permit a different
-- account to advance the ride or consume its start OTP.
