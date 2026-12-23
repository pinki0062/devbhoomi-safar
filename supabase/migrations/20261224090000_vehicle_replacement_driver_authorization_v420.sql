-- v420: Vehicle-specific replacement-driver requests and Admin authorization.
-- Branch-only. Do NOT apply to Production without explicit user approval.
-- The registered vehicles.driver_id remains unchanged; authorized replacement drivers
-- are represented separately so legacy ownership/registration links are preserved.

CREATE TABLE IF NOT EXISTS public.vehicle_driver_change_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
  registered_driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  replacement_driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  requested_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  absence_reason text NOT NULL CHECK (length(trim(absence_reason)) BETWEEN 5 AND 500),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  owner_approved_at timestamptz,
  owner_approved_by uuid REFERENCES auth.users(id) ON DELETE RESTRICT,
  admin_reviewed_at timestamptz,
  admin_reviewed_by uuid REFERENCES auth.users(id) ON DELETE RESTRICT,
  insurance_conditions_verified boolean NOT NULL DEFAULT false,
  admin_note text,
  status text NOT NULL DEFAULT 'pending_owner'
    CHECK (status IN ('pending_owner','pending_admin','approved','rejected','cancelled','expired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  CHECK (registered_driver_id <> replacement_driver_id)
);

CREATE INDEX IF NOT EXISTS vehicle_driver_change_requests_vehicle_status_idx
  ON public.vehicle_driver_change_requests(vehicle_id,status,starts_at,ends_at);
CREATE INDEX IF NOT EXISTS vehicle_driver_change_requests_replacement_idx
  ON public.vehicle_driver_change_requests(replacement_driver_id,status);

CREATE TABLE IF NOT EXISTS public.vehicle_driver_authorizations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL UNIQUE REFERENCES public.vehicle_driver_change_requests(id) ON DELETE RESTRICT,
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
  registered_driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  replacement_driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  approved_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  insurance_conditions_verified boolean NOT NULL DEFAULT false,
  revoked_at timestamptz,
  revoked_by uuid REFERENCES auth.users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  CHECK (registered_driver_id <> replacement_driver_id)
);
CREATE INDEX IF NOT EXISTS vehicle_driver_authorizations_active_idx
  ON public.vehicle_driver_authorizations(vehicle_id,replacement_driver_id,starts_at,ends_at)
  WHERE revoked_at IS NULL;

ALTER TABLE public.vehicle_driver_change_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicle_driver_authorizations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.vehicle_driver_change_requests FROM PUBLIC,anon,authenticated;
REVOKE ALL ON public.vehicle_driver_authorizations FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.driver_request_vehicle_replacement(
  p_vehicle_id uuid,
  p_replacement_driver_id uuid,
  p_absence_reason text,
  p_starts_at timestamptz,
  p_ends_at timestamptz
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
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
  IF p_replacement_driver_id=v_user OR NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=p_replacement_driver_id AND dp.verification_status='approved'
  ) THEN RAISE EXCEPTION 'Replacement driver must be a different Admin-approved driver'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_documents d
    WHERE d.driver_id=p_replacement_driver_id AND d.document_type='license' AND d.review_status='approved'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.driver_documents d
    WHERE d.driver_id=p_replacement_driver_id AND d.document_type='identity' AND d.review_status='approved'
  ) THEN RAISE EXCEPTION 'Replacement driver identity and driving licence must be approved'; END IF;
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
$$;

CREATE OR REPLACE FUNCTION public.vehicle_owner_approve_driver_change(p_request_id uuid)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
DECLARE v_request public.vehicle_driver_change_requests%ROWTYPE; v_owner uuid:=auth.uid();
BEGIN
  IF v_owner IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT r.* INTO v_request
  FROM public.vehicle_driver_change_requests r
  JOIN public.vehicles v ON v.id=r.vehicle_id
  WHERE r.id=p_request_id AND v.owner_id=v_owner AND r.status='pending_owner'
  FOR UPDATE OF r;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending owner approval request not found'; END IF;
  UPDATE public.vehicle_driver_change_requests
  SET owner_approved_at=now(),owner_approved_by=v_owner,status='pending_admin',updated_at=now()
  WHERE id=p_request_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_owner,'vehicle_replacement_owner_approved','vehicle',v_request.vehicle_id,
    jsonb_build_object('request_id',p_request_id,'replacement_driver_id',v_request.replacement_driver_id));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_vehicle_driver_change(
  p_request_id uuid,
  p_decision text,
  p_insurance_conditions_verified boolean DEFAULT false,
  p_admin_note text DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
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
  IF p_decision='approved' AND (
    NOT EXISTS (SELECT 1 FROM public.driver_profiles dp
      WHERE dp.user_id=v_request.replacement_driver_id AND dp.verification_status='approved')
    OR NOT EXISTS (SELECT 1 FROM public.driver_documents d
      WHERE d.driver_id=v_request.replacement_driver_id AND d.document_type='license' AND d.review_status='approved')
    OR NOT EXISTS (SELECT 1 FROM public.driver_documents d
      WHERE d.driver_id=v_request.replacement_driver_id AND d.document_type='identity' AND d.review_status='approved')
  ) THEN RAISE EXCEPTION 'Replacement driver verification is no longer valid'; END IF;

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
$$;

CREATE OR REPLACE FUNCTION public.driver_list_my_vehicle_driver_changes()
RETURNS TABLE(
  request_id uuid,vehicle_id uuid,registration_number text,replacement_driver_id uuid,
  absence_reason text,starts_at timestamptz,ends_at timestamptz,status text,
  admin_note text,created_at timestamptz
)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
  SELECT r.id,r.vehicle_id,v.registration_number,r.replacement_driver_id,
    r.absence_reason,r.starts_at,r.ends_at,r.status,r.admin_note,r.created_at
  FROM public.vehicle_driver_change_requests r
  JOIN public.vehicles v ON v.id=r.vehicle_id
  WHERE r.registered_driver_id=auth.uid()
     OR r.replacement_driver_id=auth.uid()
     OR v.owner_id=auth.uid()
  ORDER BY r.created_at DESC LIMIT 100;
$$;

REVOKE ALL ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz) TO authenticated;
REVOKE ALL ON FUNCTION public.vehicle_owner_approve_driver_change(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.vehicle_owner_approve_driver_change(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_review_vehicle_driver_change(uuid,text,boolean,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_vehicle_driver_change(uuid,text,boolean,text) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_list_my_vehicle_driver_changes() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_vehicle_driver_changes() TO authenticated;
