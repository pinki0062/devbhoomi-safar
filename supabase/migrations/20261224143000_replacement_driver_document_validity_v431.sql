-- v431: Re-check replacement-driver identity, latest licence and expiry at request/admin approval.
-- Branch-only. Do NOT apply to Live Supabase without explicit user approval.

CREATE OR REPLACE FUNCTION public.replacement_driver_documents_are_current(
  p_driver_id uuid,
  p_at timestamptz DEFAULT now()
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
  WITH required_types(document_type) AS (
    VALUES ('identity'::text),('license'::text),('live_photo'::text)
  ),
  latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id=p_driver_id
      AND d.vehicle_id IS NULL
      AND d.document_type IN ('identity','license','live_photo')
    ORDER BY d.document_type,d.created_at DESC,d.id DESC
  )
  SELECT p_driver_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      WHERE dp.user_id=p_driver_id AND dp.verification_status='approved'
    )
    AND NOT EXISTS (
      SELECT 1
      FROM required_types r
      LEFT JOIN latest l USING(document_type)
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (r.document_type='license' AND l.expires_at IS NULL)
         OR (l.expires_at IS NOT NULL
             AND l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
    );
$function$;

REVOKE ALL ON FUNCTION public.replacement_driver_documents_are_current(uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.replacement_driver_documents_are_current(uuid,timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_request_vehicle_replacement(
  p_vehicle_id uuid,
  p_replacement_driver_id uuid,
  p_absence_reason text,
  p_starts_at timestamptz,
  p_ends_at timestamptz
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE
  v_user uuid:=auth.uid();
  v_vehicle public.vehicles%ROWTYPE;
  v_request_id uuid;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_starts_at IS NULL OR p_ends_at IS NULL OR p_starts_at < now()
     OR p_ends_at <= p_starts_at OR p_ends_at > p_starts_at + interval '30 days' THEN
    RAISE EXCEPTION 'Replacement period must be in the future and no longer than 30 days';
  END IF;
  IF length(trim(coalesce(p_absence_reason,''))) NOT BETWEEN 5 AND 500 THEN
    RAISE EXCEPTION 'Absence reason is required';
  END IF;
  SELECT * INTO v_vehicle FROM public.vehicles
   WHERE id=p_vehicle_id AND driver_id=v_user AND active=true AND verification_status='approved'
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Only the registered driver can request a replacement for an approved active vehicle'; END IF;
  IF p_replacement_driver_id=v_user
     OR NOT public.replacement_driver_documents_are_current(p_replacement_driver_id,now()) THEN
    RAISE EXCEPTION 'Replacement driver must have current Admin-approved Aadhaar, Driving Licence, Live Photo and a non-expired licence';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.vehicle_driver_change_requests r
    WHERE r.vehicle_id=p_vehicle_id
      AND r.status IN ('pending_owner','pending_admin','approved')
      AND tstzrange(r.starts_at,r.ends_at,'[)') && tstzrange(p_starts_at,p_ends_at,'[)')
  ) THEN RAISE EXCEPTION 'This vehicle already has an overlapping replacement request'; END IF;

  INSERT INTO public.vehicle_driver_change_requests(
    vehicle_id,registered_driver_id,replacement_driver_id,requested_by,
    absence_reason,starts_at,ends_at,status
  ) VALUES (
    p_vehicle_id,v_user,p_replacement_driver_id,v_user,
    trim(p_absence_reason),p_starts_at,p_ends_at,
    CASE WHEN v_vehicle.owner_id IS NULL OR v_vehicle.owner_id=v_user THEN 'pending_admin' ELSE 'pending_owner' END
  ) RETURNING id INTO v_request_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_user,'vehicle_replacement_requested','vehicle',p_vehicle_id,
    jsonb_build_object('request_id',v_request_id,'replacement_driver_id',p_replacement_driver_id,
      'starts_at',p_starts_at,'ends_at',p_ends_at,'owner_consent_required',
      v_vehicle.owner_id IS NOT NULL AND v_vehicle.owner_id<>v_user));
  RETURN v_request_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_review_vehicle_driver_change(
  p_request_id uuid,
  p_decision text,
  p_insurance_conditions_verified boolean DEFAULT false,
  p_admin_note text DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE
  v_request public.vehicle_driver_change_requests%ROWTYPE;
  v_authorization_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE='42501';
  END IF;
  IF p_decision NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid review decision'; END IF;
  SELECT * INTO v_request FROM public.vehicle_driver_change_requests
  WHERE id=p_request_id AND status='pending_admin' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending Admin review not found'; END IF;
  IF p_decision='approved' AND p_insurance_conditions_verified IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Vehicle insurance and policy conditions must be verified before approval';
  END IF;
  IF p_decision='approved'
     AND NOT public.replacement_driver_documents_are_current(v_request.replacement_driver_id,now()) THEN
    RAISE EXCEPTION 'Replacement driver verification expired or is incomplete; current Aadhaar, Driving Licence and Live Photo approvals are required';
  END IF;

  UPDATE public.vehicle_driver_change_requests
  SET status=p_decision,admin_reviewed_at=now(),admin_reviewed_by=auth.uid(),
      insurance_conditions_verified=p_insurance_conditions_verified,
      admin_note=nullif(trim(coalesce(p_admin_note,'')),''),updated_at=now()
  WHERE id=p_request_id;

  IF p_decision='approved' THEN
    INSERT INTO public.vehicle_driver_authorizations(
      request_id,vehicle_id,registered_driver_id,replacement_driver_id,
      approved_by,starts_at,ends_at,insurance_conditions_verified
    ) VALUES (
      v_request.id,v_request.vehicle_id,v_request.registered_driver_id,v_request.replacement_driver_id,
      auth.uid(),v_request.starts_at,v_request.ends_at,true
    ) RETURNING id INTO v_authorization_id;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'vehicle_replacement_admin_'||p_decision,'vehicle',v_request.vehicle_id,
    jsonb_build_object('request_id',p_request_id,'replacement_driver_id',v_request.replacement_driver_id,
      'insurance_conditions_verified',p_insurance_conditions_verified,'admin_note',p_admin_note));
  RETURN v_authorization_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_review_vehicle_driver_change(uuid,text,boolean,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_vehicle_driver_change(uuid,text,boolean,text) TO authenticated;
