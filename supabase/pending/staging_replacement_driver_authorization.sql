-- v420: Vehicle-specific replacement-driver requests and Admin authorization.
-- Staging only. Source reviewed against current deployed functions; no Production deployment.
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

REVOKE ALL ON FUNCTION public.replacement_driver_documents_are_current(uuid,timestamptz) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.replacement_driver_documents_are_current(uuid,timestamptz) TO service_role;

CREATE OR REPLACE FUNCTION public.replacement_vehicle_documents_are_current(
  p_registered_driver_id uuid,
  p_vehicle_id uuid,
  p_at timestamptz DEFAULT now()
)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
  WITH required(document_type) AS (
    VALUES ('rc'::text),('pollution'::text),('insurance'::text),('fitness'::text),('permit'::text)
  ),
  latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id=p_registered_driver_id
      AND d.vehicle_id=p_vehicle_id
      AND d.document_type IN ('rc','pollution','insurance','fitness','permit')
    ORDER BY d.document_type,d.created_at DESC,d.id DESC
  )
  SELECT p_registered_driver_id IS NOT NULL AND p_vehicle_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.vehicles v
      WHERE v.id=p_vehicle_id AND v.driver_id=p_registered_driver_id
        AND v.active=true AND v.verification_status='approved'
    )
    AND NOT EXISTS (
      SELECT 1 FROM required r
      LEFT JOIN latest l USING(document_type)
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (r.document_type IN ('pollution','insurance','fitness','permit')
             AND (l.expires_at IS NULL
                  OR l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date))
    );
$function$;
REVOKE ALL ON FUNCTION public.replacement_vehicle_documents_are_current(uuid,uuid,timestamptz) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.replacement_vehicle_documents_are_current(uuid,uuid,timestamptz) TO service_role;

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
  WHERE r.id=p_request_id AND v.owner_id=v_owner AND r.status='pending_owner' AND r.starts_at>now() AND r.ends_at>now()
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

CREATE OR REPLACE FUNCTION public.admin_list_vehicle_driver_change_requests()
RETURNS TABLE(
 request_id uuid, vehicle_id uuid, registration_number text, registered_driver_id uuid,
 replacement_driver_id uuid, replacement_driver_name text, replacement_driver_phone text,
 absence_reason text, starts_at timestamptz, ends_at timestamptz, request_status text,
 owner_consent_at timestamptz, admin_note text, insurance_conditions_verified boolean
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
   RAISE EXCEPTION 'Admin permission required';
 END IF;

 RETURN QUERY
 SELECT r.id,r.vehicle_id,v.registration_number,r.registered_driver_id,
   r.replacement_driver_id,pr.full_name,pr.phone,r.absence_reason,r.starts_at,r.ends_at,
   r.status,r.owner_approved_at,r.admin_note,coalesce(a.insurance_conditions_verified,false)
 FROM public.vehicle_driver_change_requests r
 JOIN public.vehicles v ON v.id=r.vehicle_id
 JOIN public.profiles pr ON pr.id=r.replacement_driver_id
 LEFT JOIN public.vehicle_driver_authorizations a ON a.request_id=r.id
 ORDER BY CASE WHEN r.status IN ('pending_owner','pending_admin') THEN 0 ELSE 1 END,
          r.created_at DESC
 LIMIT 200;
END
$function$;

REVOKE ALL ON FUNCTION public.admin_list_vehicle_driver_change_requests() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_vehicle_driver_change_requests() TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_search_approved_replacement_candidates(p_phone text)
RETURNS TABLE(driver_id uuid,full_name text,phone text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE phone10 text:=right(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g'),10);
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved') THEN RAISE EXCEPTION 'Approved driver required' USING ERRCODE='42501'; END IF;
 IF regexp_replace(coalesce(p_phone,''),'[^0-9]','','g') !~ '^(91)?[6-9][0-9]{9}$' THEN RETURN; END IF;
 RETURN QUERY SELECT d.user_id,coalesce(p.full_name,'Driver'),phone10
 FROM public.driver_profiles d JOIN auth.users u ON u.id=d.user_id AND u.phone_confirmed_at IS NOT NULL
 LEFT JOIN public.profiles p ON p.id=d.user_id
 WHERE d.user_id<>auth.uid() AND regexp_replace(coalesce(u.phone,''),'[^0-9]','','g') IN (phone10,'91'||phone10)
 AND public.replacement_driver_documents_are_current(d.user_id,now()) LIMIT 2;
END $$;

CREATE OR REPLACE FUNCTION public.driver_request_vehicle_replacement(p_vehicle_id uuid,p_replacement_driver_id uuid,p_absence_reason text,p_starts_at timestamptz,p_ends_at timestamptz)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,private,pg_temp AS $$
DECLARE me uuid:=auth.uid(); v public.vehicles%ROWTYPE; request uuid;
BEGIN
 IF me IS NULL OR p_replacement_driver_id IS NULL OR p_replacement_driver_id=me THEN RAISE EXCEPTION 'Select a different approved driver'; END IF;
 IF p_starts_at IS NULL OR p_ends_at IS NULL OR p_starts_at<now() OR p_ends_at<=p_starts_at OR p_ends_at>p_starts_at+interval '30 days' THEN RAISE EXCEPTION 'Choose a future replacement period up to 30 days'; END IF;
 IF length(trim(coalesce(p_absence_reason,''))) NOT BETWEEN 5 AND 500 THEN RAISE EXCEPTION 'Enter the reason for leave'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('replacement:'||p_replacement_driver_id::text,0));
 SELECT * INTO v FROM public.vehicles WHERE id=p_vehicle_id AND driver_id=me AND active AND verification_status='approved' FOR UPDATE;
 IF NOT FOUND OR NOT public.replacement_driver_documents_are_current(me,p_starts_at) THEN RAISE EXCEPTION 'Only an approved registered driver can request a replacement'; END IF;
 IF NOT public.replacement_driver_documents_are_current(p_replacement_driver_id,p_ends_at) OR NOT public.replacement_vehicle_documents_are_current(me,p_vehicle_id,p_ends_at) THEN RAISE EXCEPTION 'Driver or vehicle documents do not cover the replacement period'; END IF;
 IF EXISTS(SELECT 1 FROM public.vehicle_driver_change_requests r WHERE (r.vehicle_id=p_vehicle_id OR r.replacement_driver_id=p_replacement_driver_id) AND r.status IN ('pending_owner','pending_admin','approved') AND tstzrange(r.starts_at,r.ends_at,'[)')&&tstzrange(p_starts_at,p_ends_at,'[)')) THEN RAISE EXCEPTION 'An overlapping replacement request already exists'; END IF;
 INSERT INTO public.vehicle_driver_change_requests(vehicle_id,registered_driver_id,replacement_driver_id,requested_by,absence_reason,starts_at,ends_at,status)
 VALUES(v.id,me,p_replacement_driver_id,me,trim(p_absence_reason),p_starts_at,p_ends_at,CASE WHEN v.owner_id IS NULL OR v.owner_id=me THEN 'pending_admin' ELSE 'pending_owner' END) RETURNING id INTO request;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(me,'vehicle_replacement_requested','vehicle',v.id,jsonb_build_object('request_id',request));
 RETURN request;
END $$;

CREATE OR REPLACE FUNCTION public.admin_review_vehicle_driver_change(p_request_id uuid,p_decision text,p_insurance_conditions_verified boolean DEFAULT false,p_admin_note text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,private,pg_temp AS $$
DECLARE r public.vehicle_driver_change_requests%ROWTYPE; v public.vehicles%ROWTYPE; v_authorization_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE='42501'; END IF;
 IF p_decision NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid decision'; END IF;
 SELECT * INTO r FROM public.vehicle_driver_change_requests WHERE id=p_request_id AND status='pending_admin' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Pending review not found'; END IF;
 IF p_decision='approved' THEN
   PERFORM pg_advisory_xact_lock(hashtextextended('replacement:'||r.replacement_driver_id::text,0));
   SELECT * INTO v FROM public.vehicles WHERE id=r.vehicle_id FOR UPDATE;
   IF NOT FOUND OR v.driver_id<>r.registered_driver_id OR r.starts_at<=now() OR r.ends_at<=now()
      OR (v.owner_id IS NOT NULL AND v.owner_id<>r.registered_driver_id AND (r.owner_approved_by IS DISTINCT FROM v.owner_id OR r.owner_approved_at IS NULL)) THEN RAISE EXCEPTION 'Current owner consent or replacement dates are invalid'; END IF;
   IF p_insurance_conditions_verified IS DISTINCT FROM true OR NOT public.replacement_driver_documents_are_current(r.replacement_driver_id,r.ends_at) OR NOT public.replacement_vehicle_documents_are_current(r.registered_driver_id,r.vehicle_id,r.ends_at) THEN RAISE EXCEPTION 'Current driver, vehicle documents and insurance conditions must be verified'; END IF;
   IF EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a WHERE (a.vehicle_id=r.vehicle_id OR a.replacement_driver_id=r.replacement_driver_id) AND a.revoked_at IS NULL AND tstzrange(a.starts_at,a.ends_at,'[)')&&tstzrange(r.starts_at,r.ends_at,'[)')) THEN RAISE EXCEPTION 'Overlapping replacement authorization'; END IF;
   -- An already assigned ride is never silently reassigned. Resolve it before approval.
   IF EXISTS(SELECT 1 FROM public.bookings b WHERE (b.vehicle_id=r.vehicle_id OR b.driver_id=r.replacement_driver_id) AND b.status IN ('accepted','driver_arriving','ongoing') AND tstzrange(b.scheduled_at,b.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(b.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')&&tstzrange(r.starts_at,r.ends_at,'[)')) THEN RAISE EXCEPTION 'Existing ride overlaps replacement period'; END IF;
   IF EXISTS(SELECT 1 FROM public.shared_taxi_trips t WHERE (t.vehicle_id=r.vehicle_id OR t.driver_id=r.replacement_driver_id) AND t.status IN ('scheduled','started') AND t.departure_at<r.ends_at AND t.departure_at>=r.starts_at-interval '12 hours') THEN RAISE EXCEPTION 'Existing Sharing trip overlaps replacement period; resolve it first'; END IF;
 END IF;
 UPDATE public.vehicle_driver_change_requests SET status=p_decision,admin_reviewed_at=now(),admin_reviewed_by=auth.uid(),insurance_conditions_verified=coalesce(p_insurance_conditions_verified,false),admin_note=nullif(trim(coalesce(p_admin_note,'')),''),updated_at=now() WHERE id=r.id;
 IF p_decision='approved' THEN
 INSERT INTO public.vehicle_driver_authorizations(request_id,vehicle_id,registered_driver_id,replacement_driver_id,approved_by,starts_at,ends_at,insurance_conditions_verified)
 VALUES(r.id,r.vehicle_id,r.registered_driver_id,r.replacement_driver_id,auth.uid(),r.starts_at,r.ends_at,true) RETURNING id INTO v_authorization_id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'vehicle_replacement_admin_'||p_decision,'vehicle',r.vehicle_id,jsonb_build_object('request_id',r.id,'insurance_conditions_verified',p_insurance_conditions_verified));
 RETURN v_authorization_id;
END $$;

REVOKE ALL ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz),public.vehicle_owner_approve_driver_change(uuid),public.admin_review_vehicle_driver_change(uuid,text,boolean,text),public.driver_list_my_vehicle_driver_changes(),public.driver_search_approved_replacement_candidates(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_request_vehicle_replacement(uuid,uuid,text,timestamptz,timestamptz),public.vehicle_owner_approve_driver_change(uuid),public.admin_review_vehicle_driver_change(uuid,text,boolean,text),public.driver_list_my_vehicle_driver_changes(),public.driver_search_approved_replacement_candidates(text) TO authenticated;

ALTER TABLE public.bookings ADD COLUMN IF NOT EXISTS registered_driver_id uuid REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
 ADD COLUMN IF NOT EXISTS actual_driver_id uuid REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
 ADD COLUMN IF NOT EXISTS actual_driver_snapshot jsonb;
CREATE OR REPLACE FUNCTION public.driver_is_authorized_vehicle_operator(p_driver_id uuid,p_vehicle_id uuid,p_at timestamptz DEFAULT now())
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
SELECT EXISTS(
 SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.active AND v.verification_status='approved'
 AND public.replacement_driver_documents_are_current(p_driver_id,p_at)
 AND public.replacement_vehicle_documents_are_current(v.driver_id,v.id,p_at)
 AND ((v.driver_id=p_driver_id AND NOT EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a WHERE a.vehicle_id=v.id AND a.revoked_at IS NULL AND a.starts_at<=p_at AND a.ends_at>p_at))
 OR EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a JOIN public.vehicle_driver_change_requests r ON r.id=a.request_id AND r.status='approved'
 WHERE a.vehicle_id=v.id AND a.registered_driver_id=v.driver_id AND a.replacement_driver_id=p_driver_id AND a.revoked_at IS NULL AND a.insurance_conditions_verified AND a.starts_at<=p_at AND a.ends_at>p_at))
)
$$;
REVOKE ALL ON FUNCTION public.driver_is_authorized_vehicle_operator(uuid,uuid,timestamptz) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.replacement_operator_covers_ride(p_driver uuid,p_vehicle uuid,p_start timestamptz,p_end timestamptz)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
SELECT p_end>p_start AND public.driver_is_authorized_vehicle_operator(p_driver,p_vehicle,p_start)
 AND public.driver_is_authorized_vehicle_operator(p_driver,p_vehicle,p_end-interval '1 second')
 AND EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle AND
 ((v.driver_id=p_driver AND NOT EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a WHERE a.vehicle_id=v.id AND a.revoked_at IS NULL AND tstzrange(a.starts_at,a.ends_at,'[)')&&tstzrange(p_start,p_end,'[)')))
 OR (v.driver_id<>p_driver AND EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a WHERE a.vehicle_id=v.id AND a.replacement_driver_id=p_driver AND a.revoked_at IS NULL AND a.insurance_conditions_verified AND a.starts_at<=p_start AND a.ends_at>=p_end)))
 )
$$;
REVOKE ALL ON FUNCTION private.replacement_operator_covers_ride(uuid,uuid,timestamptz,timestamptz) FROM PUBLIC,anon,authenticated;
-- Respect the existing document gate. Personal ride assignment may use a precisely
-- authorized replacement; other modes retain existing owner/driver checks.
DO $patch$
DECLARE d text; a text:='d:=new.driver_id;v:=new.vehicle_id;at_time:=new.scheduled_at;';
BEGIN
 SELECT pg_get_functiondef('private.guard_driver_new_service_documents()'::regprocedure) INTO d;
 IF position(a in d)=0 THEN RAISE EXCEPTION 'service document guard anchor missing'; END IF;
 d:=replace(d,a,a||$body$
  IF new.booking_type='outstation_personal' THEN
   IF NOT private.replacement_operator_covers_ride(d,v,greatest(now(),coalesce(at_time,now())),greatest(now(),coalesce(at_time,now()))+make_interval(hours=>greatest(2,ceil(coalesce(nullif(new.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1))) THEN
    RAISE EXCEPTION 'Current approved operator and vehicle documents are required for the full journey';
   END IF;
   RETURN NEW;
  END IF;$body$);
 -- Keep Local and Sharing off the replacement operator until their separate flows
 -- support the actual operator consistently; block registered vehicle use during absence.
 a:=' if d is null or v is null or not exists';
 IF position(a in d)=0 THEN RAISE EXCEPTION 'service document owner guard anchor missing'; END IF;
 d:=replace(d,a,$body$
 IF EXISTS(SELECT 1 FROM public.vehicle_driver_authorizations a WHERE a.vehicle_id=v AND a.revoked_at IS NULL AND a.starts_at<=coalesce(at_time,now()) AND a.ends_at>coalesce(at_time,now())) THEN RAISE EXCEPTION 'Vehicle has an active replacement period'; END IF;
 if d is null or v is null or not exists$body$);
 EXECUTE d;
END $patch$;
-- Revalidate operator for Personal rides, snapshot actual driver (no raw phone) and prevent overlapping vehicle assignments.
DO $patch$
DECLARE d text; old text; new text;
BEGIN
 SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO d;
 old:='IF v_quoted_driver_id IS DISTINCT FROM v_driver_id OR v_quoted_vehicle_id IS NULL THEN';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'accept quote anchor missing'; END IF;
 d:=replace(d,old,'IF v_quoted_driver_id IS NULL OR v_quoted_vehicle_id IS NULL THEN');
 old:='AND v.driver_id=v_driver_id'||chr(10)||'AND v.active=true';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'accept vehicle anchor missing'; END IF;
 d:=replace(d,old,'AND v.driver_id=v_quoted_driver_id'||chr(10)||'AND private.replacement_operator_covers_ride(v_driver_id,v.id,greatest(now(),v_scheduled_at),greatest(now(),v_scheduled_at)+make_interval(hours=>greatest(2,ceil(coalesce(v_booking_distance_km,35)/35)::integer+1)))'||chr(10)||'AND v.active=true');
 old:='UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status=''accepted'''||chr(10)||'WHERE id=p_booking_id AND status=''pending'' AND driver_id IS NULL;';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'accept snapshot anchor missing'; END IF;
 new:=$body$PERFORM 1 FROM public.vehicles WHERE id=v_vehicle_id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.bookings x WHERE x.vehicle_id=v_vehicle_id AND x.id<>p_booking_id AND x.status IN ('accepted','driver_arriving','ongoing') AND tstzrange(x.scheduled_at,x.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(x.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')&&tstzrange(v_scheduled_at,v_scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(v_booking_distance_km,35)/35)::integer+1)),'[)')) THEN RAISE EXCEPTION 'Vehicle already assigned to an overlapping ride'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted',
 registered_driver_id=(SELECT v.driver_id FROM public.vehicles v WHERE id=v_vehicle_id),actual_driver_id=v_driver_id,
 actual_driver_snapshot=(SELECT jsonb_build_object('driver_id',v_driver_id,'full_name',coalesce(p.full_name,''),'vehicle_id',v.id,'registration_number',v.registration_number,'is_replacement',v.driver_id<>v_driver_id) FROM public.vehicles v JOIN public.driver_profiles dp ON dp.user_id=v_driver_id LEFT JOIN public.profiles p ON p.id=dp.user_id WHERE v.id=v_vehicle_id)
 WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;$body$;
 d:=replace(d,old,new);EXECUTE d;
 SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO d;
 old:='and b.fare_snapshot->>''driver_id''=v_driver_id::text';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'list quote anchor missing'; END IF;
 d:=replace(d,old,'and b.fare_snapshot->>''driver_id'' is not null');
 old:='and v.driver_id=v_driver_id and v.active=true';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'list operator anchor missing'; END IF;
 d:=replace(d,old,'and v.driver_id=nullif(b.fare_snapshot->>''driver_id'','''')::uuid and private.replacement_operator_covers_ride(v_driver_id,v.id,greatest(now(),b.scheduled_at),greatest(now(),b.scheduled_at)+make_interval(hours=>greatest(2,ceil(coalesce(nullif(b.fare_snapshot->>''distance_km'','''')::numeric,35)/35)::integer+1))) and v.active=true');
 EXECUTE d;
END $patch$;
-- Extend current document trigger without dropping existing permit checks or ongoing booking assignments.
DO $patch$
DECLARE d text; anchor text:='  RETURN NEW;';
BEGIN
 SELECT pg_get_functiondef('public.guard_driver_required_document_upload()'::regprocedure) INTO d;
 IF position(anchor in d)=0 THEN RAISE EXCEPTION 'document upload guard anchor missing'; END IF;
 d:=replace(d,anchor,$body$
 IF NEW.document_type IN ('identity','license','rc','pollution','insurance','fitness','permit','live_photo') THEN
 UPDATE public.vehicle_driver_authorizations SET revoked_at=now(),revoked_by=auth.uid() WHERE revoked_at IS NULL AND ends_at>now() AND (replacement_driver_id=NEW.driver_id OR (registered_driver_id=NEW.driver_id AND (NEW.vehicle_id IS NULL OR vehicle_id=NEW.vehicle_id)));
 UPDATE public.vehicle_driver_change_requests SET status='expired',updated_at=now(),admin_note=concat_ws(' | ',nullif(admin_note,''),'Mandatory document resubmitted; fresh verification required.')
 WHERE status='approved' AND ends_at>now() AND (replacement_driver_id=NEW.driver_id OR (registered_driver_id=NEW.driver_id AND (NEW.vehicle_id IS NULL OR vehicle_id=NEW.vehicle_id)));
 END IF;
 RETURN NEW;$body$);
 EXECUTE d;
END $patch$;
