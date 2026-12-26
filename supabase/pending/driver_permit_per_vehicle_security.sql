-- Driver security: Staging-only application before production review.
begin;
alter table public.driver_documents drop constraint driver_documents_document_type_check;
alter table public.driver_documents add constraint driver_documents_document_type_check check(document_type in ('license','rc','identity','other','pollution','insurance','live_photo','fitness','permit'));
CREATE OR REPLACE FUNCTION private.driver_documents_are_current_v377(p_driver_id uuid, p_at timestamp with time zone DEFAULT now())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH required_driver_types(document_type) AS (
    VALUES ('identity'::text),('license'::text),('live_photo'::text)
  ),
  latest_driver AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id=p_driver_id AND d.vehicle_id IS NULL
    ORDER BY d.document_type,d.created_at DESC,d.id DESC
  ),
  vehicle_rows AS (
    SELECT v.id AS vehicle_id
    FROM public.vehicles v
    WHERE v.driver_id=p_driver_id
  ),
  required_vehicle_types(document_type) AS (
    VALUES ('rc'::text),('pollution'::text),('insurance'::text),('fitness'::text),('permit'::text)
  ),
  latest_vehicle AS (
    SELECT DISTINCT ON (d.vehicle_id,d.document_type)
      d.vehicle_id,d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    JOIN vehicle_rows v ON v.vehicle_id=d.vehicle_id
    WHERE d.driver_id=p_driver_id
    ORDER BY d.vehicle_id,d.document_type,d.created_at DESC,d.id DESC
  )
  SELECT p_driver_id IS NOT NULL
    AND EXISTS (SELECT 1 FROM vehicle_rows)
    AND NOT EXISTS (
      SELECT 1 FROM required_driver_types r
      LEFT JOIN latest_driver l USING(document_type)
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (l.document_type='license' AND l.expires_at IS NULL)
         OR (l.expires_at IS NOT NULL AND l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
    )
    AND NOT EXISTS (
      SELECT 1
      FROM vehicle_rows v
      CROSS JOIN required_vehicle_types r
      LEFT JOIN latest_vehicle l
        ON l.vehicle_id=v.vehicle_id AND l.document_type=r.document_type
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (
           r.document_type IN ('pollution','insurance','fitness','permit')
           AND (l.expires_at IS NULL
                OR l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
         )
    );
$function$;
CREATE OR REPLACE FUNCTION private.sync_driver_document_expiry_v377()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
BEGIN
  IF TG_OP='UPDATE' AND NEW.expires_on IS DISTINCT FROM OLD.expires_on
      AND NEW.expires_at IS NOT DISTINCT FROM OLD.expires_at THEN
    NEW.expires_at:=NEW.expires_on;
  ELSIF TG_OP='INSERT' THEN
    NEW.expires_at:=COALESCE(NEW.expires_at,NEW.expires_on);
  END IF;
  NEW.expires_on:=NEW.expires_at;
  NEW.expiry_applicable:=NEW.expires_at IS NOT NULL OR NEW.document_type IN ('license','pollution','insurance','fitness','permit');
  IF NEW.document_type IN ('license','pollution','insurance','fitness','permit')
      AND (NEW.expires_at IS NULL OR ((TG_OP='INSERT' OR NEW.review_status='approved')
           AND NEW.expires_at < (now() AT TIME ZONE 'Asia/Kolkata')::date)) THEN
    RAISE EXCEPTION 'A valid expiry date is required for Licence, Pollution, Insurance, Fitness and Commercial Permit documents.';
  END IF;
  RETURN NEW;
END $function$;
CREATE OR REPLACE FUNCTION public.guard_driver_document_vehicle_binding()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_vehicle_driver uuid; v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
BEGIN
  IF NEW.document_type IN ('rc','pollution','insurance','fitness','permit') THEN
    IF NEW.vehicle_id IS NULL THEN
      IF TG_OP='INSERT' OR NEW.review_status='approved' THEN
        RAISE EXCEPTION 'Vehicle document approval requires an exact vehicle link. Legacy unlinked documents cannot be approved.';
      END IF;
      RETURN NEW;
    END IF;

    SELECT v.driver_id INTO v_vehicle_driver
    FROM public.vehicles v
    WHERE v.id=NEW.vehicle_id
    FOR KEY SHARE;

    IF v_vehicle_driver IS DISTINCT FROM NEW.driver_id THEN
      RAISE EXCEPTION 'Selected vehicle does not belong to this driver.';
    END IF;

    IF NEW.review_status='approved'
       AND NEW.document_type IN ('pollution','insurance','fitness','permit')
       AND (NEW.expires_at IS NULL OR NEW.expires_at < v_today) THEN
      RAISE EXCEPTION 'Pollution, Insurance, Fitness and Commercial Permit documents need a valid expiry date before Admin approval.';
    END IF;
  ELSIF NEW.vehicle_id IS NOT NULL THEN
    RAISE EXCEPTION 'Aadhaar, Driving Licence and Live Photo are driver-level documents and must not be linked to a vehicle.';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.guard_driver_required_document_upload()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_status text;
BEGIN
  IF NEW.document_type IN ('identity','license','rc','pollution','insurance','fitness','permit','live_photo') THEN
    SELECT verification_status INTO v_status
    FROM public.driver_profiles
    WHERE user_id=NEW.driver_id
    FOR UPDATE;

    IF v_status='approved' THEN
      UPDATE public.driver_profiles
      SET verification_status='pending',online=false
      WHERE user_id=NEW.driver_id;

      UPDATE public.vehicles SET active=false WHERE driver_id=NEW.driver_id;

      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
      VALUES(auth.uid(),'driver_auto_returned_to_pending','driver',NEW.driver_id,
        jsonb_build_object(
          'reason','required_document_reuploaded',
          'document_type',NEW.document_type,
          'document_id',NEW.id,
          'vehicle_id',NEW.vehicle_id,
          'required_driver_documents',ARRAY['identity','license','live_photo'],
          'required_vehicle_documents',ARRAY['rc','pollution','insurance','fitness','permit']
        ));
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.enforce_vehicle_rc_capacity_before_activation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_latest_rc_status text;
BEGIN
IF NEW.active IS TRUE OR NEW.verification_status = 'approved' THEN
SELECT d.review_status INTO v_latest_rc_status
FROM public.driver_documents d
WHERE d.driver_id=NEW.driver_id AND d.vehicle_id=NEW.id AND d.document_type='rc'
ORDER BY d.created_at DESC, d.id DESC LIMIT 1;
IF NEW.rc_capacity_verified IS DISTINCT FROM TRUE
OR NEW.rc_passenger_capacity IS NULL
OR NEW.seats IS DISTINCT FROM NEW.rc_passenger_capacity
OR NEW.rc_capacity_verified_by IS NULL
OR NEW.rc_capacity_verified_at IS NULL
OR v_latest_rc_status IS DISTINCT FROM 'approved' THEN
RAISE EXCEPTION 'Vehicle cannot be approved or activated until the latest RC is approved and Admin verifies passenger capacity';
END IF;
END IF;
RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.invalidate_vehicle_capacity_on_latest_rc_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
IF NEW.document_type IS DISTINCT FROM 'rc' OR NEW.vehicle_id IS NULL THEN RETURN NEW; END IF;
IF EXISTS (
SELECT 1 FROM public.driver_documents newer
WHERE newer.driver_id=NEW.driver_id AND newer.vehicle_id=NEW.vehicle_id AND newer.document_type='rc'
AND (newer.created_at,newer.id) > (NEW.created_at,NEW.id)
) THEN RETURN NEW; END IF;
UPDATE public.vehicles v
SET active=false, verification_status='pending', rc_passenger_capacity=NULL,
rc_capacity_verified=false, rc_capacity_verified_by=NULL, rc_capacity_verified_at=NULL
WHERE v.driver_id=NEW.driver_id AND v.id=NEW.vehicle_id
AND (v.active IS TRUE OR v.verification_status='approved' OR v.rc_capacity_verified IS TRUE);
RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.admin_verify_driver_vehicle_rc_capacity(p_vehicle_id uuid, p_passenger_capacity integer)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
v_driver_id uuid;
v_status text;
v_latest_rc_id uuid;
v_latest_rc_status text;
BEGIN
IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
RAISE EXCEPTION 'Driver verification permission required';
END IF;
IF p_vehicle_id IS NULL OR p_passenger_capacity IS NULL OR p_passenger_capacity NOT BETWEEN 1 AND 20 THEN
RAISE EXCEPTION 'Invalid RC passenger capacity';
END IF;
SELECT driver_id, verification_status INTO v_driver_id, v_status
FROM public.vehicles WHERE id = p_vehicle_id FOR UPDATE;
IF v_driver_id IS NULL OR v_status <> 'pending' THEN
RAISE EXCEPTION 'Pending vehicle not found';
END IF;
SELECT d.id, d.review_status INTO v_latest_rc_id, v_latest_rc_status
FROM public.driver_documents d
WHERE d.driver_id = v_driver_id AND d.vehicle_id=p_vehicle_id AND d.document_type = 'rc'
ORDER BY d.created_at DESC, d.id DESC LIMIT 1;
IF v_latest_rc_id IS NULL OR v_latest_rc_status IS DISTINCT FROM 'approved' THEN
RAISE EXCEPTION 'The latest RC document of this exact vehicle must be approved before capacity verification';
END IF;
UPDATE public.vehicles SET
seats = p_passenger_capacity,
rc_passenger_capacity = p_passenger_capacity,
rc_capacity_verified = true,
rc_capacity_verified_by = auth.uid(),
rc_capacity_verified_at = now(),
verification_status = 'approved',
active = true,
review_note = NULL
WHERE id = p_vehicle_id;
INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
VALUES (auth.uid(), 'driver_vehicle_rc_capacity_verified', 'vehicle', p_vehicle_id,
jsonb_build_object('driver_id', v_driver_id, 'rc_document_id', v_latest_rc_id,
'rc_passenger_capacity', p_passenger_capacity, 'source', 'latest_approved_rc_document'));
INSERT INTO public.notifications(user_id, title, body)
VALUES (v_driver_id, 'Vehicle RC capacity verified | RC क्षमता सत्यापित',
'Your vehicle RC passenger capacity was verified and the vehicle approved. | आपकी गाड़ी की RC Passenger Capacity सत्यापित करके वाहन स्वीकृत कर दिया गया है।');
RETURN true;
END;
$function$;
CREATE OR REPLACE FUNCTION public.driver_set_online(p_online boolean)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare v_user uuid:=auth.uid();
begin
if v_user is null then raise exception 'Login required'; end if;
if not exists(select 1 from public.driver_profiles where user_id=v_user and verification_status='approved') then
raise exception 'Driver approval is required before going online';
end if;
if coalesce(p_online,false) then
if not private.driver_documents_are_current_v377(v_user,now()) then raise exception 'Complete current approved documents including Commercial Permit for each vehicle before going online'; end if;
if not exists(select 1 from public.vehicles where driver_id=v_user and active=true and verification_status='approved') then
raise exception 'At least one active approved vehicle is required';
end if;
if not exists(select 1 from public.driver_profiles dp
where dp.user_id=v_user and cardinality(coalesce(dp.selected_districts,array[]::text[]))>0) then
raise exception 'Online होने से पहले कम-से-कम एक District चुनकर Save करें।';
end if;
if exists(
select 1 from public.driver_profiles dp
cross join lateral unnest(coalesce(dp.selected_districts,array[]::text[])) chosen(district)
where dp.user_id=v_user and not public.driver_is_eligible_for_district(v_user,chosen.district)
) then
raise exception 'आपके चुने हुए जिलों में कोई जिला Admin की Active/Authorized सूची में नहीं है। Districts दोबारा Save करें।';
end if;
else
delete from public.driver_live_presence where driver_id=v_user;
end if;
update public.driver_profiles set online=coalesce(p_online,false) where user_id=v_user;
return true;
end;
$function$;
CREATE OR REPLACE FUNCTION public.driver_save_rc_ocr_metadata(p_document_id uuid, p_ocr_text text, p_registration_number text, p_passenger_capacity integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare v_user uuid := auth.uid();
begin
if v_user is null then raise exception 'Authentication required'; end if;
if p_ocr_text is null or length(p_ocr_text) > 20000 then
raise exception 'OCR text is missing or too long';
end if;
if p_registration_number is not null and length(p_registration_number) > 20 then
raise exception 'Invalid registration number';
end if;
if p_passenger_capacity is not null and (p_passenger_capacity < 1 or p_passenger_capacity > 100) then
raise exception 'Invalid passenger capacity';
end if;
update public.driver_documents
set ocr_text=p_ocr_text,
ocr_registration_number=nullif(upper(regexp_replace(coalesce(p_registration_number,''),'[^A-Z0-9]','','g')),''),
ocr_passenger_capacity=p_passenger_capacity,
ocr_engine='google_mlkit_on_device',
review_status='pending'
where id=p_document_id and driver_id=v_user and document_type='rc' and review_status='pending';
if not found then raise exception 'Pending RC document not found or not owned by current driver'; end if;
end;
$function$;
CREATE OR REPLACE FUNCTION public.admin_set_driver_status(p_driver_id uuid, p_status text, p_review_note text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
v_old_status text;
v_missing text[] := ARRAY[]::text[];
v_doc_type text;
v_doc_status text;
v_note text := NULLIF(trim(p_review_note),'');
v_title text;
v_body text;
BEGIN
IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
RAISE EXCEPTION 'Driver verification permission required';
END IF;
IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
RAISE EXCEPTION 'Invalid driver or status';
END IF;
IF p_status='rejected' AND v_note IS NULL THEN
RAISE EXCEPTION 'Driver rejection reason is required';
END IF;
SELECT verification_status INTO v_old_status
FROM public.driver_profiles WHERE user_id=p_driver_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;

IF p_status='approved' THEN
IF NOT private.driver_documents_are_current_v377(p_driver_id,now()) THEN
RAISE EXCEPTION 'Driver approval requires latest current Aadhaar, Licence, Live Photo and each vehicle RC, Pollution, Insurance, Fitness and Commercial Permit';
END IF;
FOREACH v_doc_type IN ARRAY ARRAY['identity','license','live_photo'] LOOP
SELECT d.review_status INTO v_doc_status
FROM public.driver_documents d
WHERE d.driver_id=p_driver_id AND d.document_type=v_doc_type
ORDER BY d.created_at DESC,d.id DESC LIMIT 1;
IF v_doc_status IS DISTINCT FROM 'approved' THEN
v_missing := array_append(v_missing,v_doc_type);
END IF;
END LOOP;
IF NOT EXISTS (
SELECT 1 FROM public.vehicles v
WHERE v.driver_id=p_driver_id AND v.verification_status='approved'
) THEN
v_missing := array_append(v_missing,'approved_vehicle');
END IF;
IF cardinality(v_missing)>0 THEN
RAISE EXCEPTION 'Driver cannot be approved. Missing requirements: %',array_to_string(v_missing,', ');
END IF;
END IF;

UPDATE public.driver_profiles
SET verification_status=p_status, online=false,
review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END
WHERE user_id=p_driver_id;
UPDATE public.vehicles
SET active=(p_status='approved' AND verification_status='approved')
WHERE driver_id=p_driver_id;

INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,jsonb_build_object(
'old_status',v_old_status,'new_status',p_status,
'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END,
'approval_requires_latest_documents',ARRAY['identity','license','live_photo','rc','pollution','insurance','fitness','permit'],
'approval_requires_approved_vehicle',true,
'service_area_selection_required_for_driver_approval',false
));

v_title:=CASE p_status
WHEN 'approved' THEN 'Driver application approved | आवेदन स्वीकृत'
WHEN 'rejected' THEN 'Driver application rejected | आवेदन अस्वीकृत'
ELSE 'Driver account suspended | खाता निलंबित'
END;
v_body:=CASE p_status
WHEN 'approved' THEN 'Your driver application is approved. You can go online when an approved active vehicle is available. | आपका ड्राइवर आवेदन स्वीकृत है।'
WHEN 'rejected' THEN 'Your driver application was rejected. Reason: '||v_note||' | कारण: '||v_note
ELSE 'Your driver account has been suspended. Contact support for help. | सहायता के लिए सपोर्ट से संपर्क करें।'
END;
INSERT INTO public.notifications(user_id,title,body) VALUES(p_driver_id,v_title,v_body);
RETURN true;
END;
$function$;
-- Additional trigger on online updates; existing approval-status trigger remains.
create or replace function private.guard_driver_online_documents() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.online and not private.driver_documents_are_current_v377(new.user_id,now()) then
   raise exception 'Current approved driver and vehicle documents including Commercial Permit are required';
 end if;
 return new;
end $$;
revoke all on function private.guard_driver_online_documents() from public,anon,authenticated;
create trigger trg_driver_online_document_guard before update of online on public.driver_profiles for each row when(new.online) execute function private.guard_driver_online_documents();

-- Read the current approved status for a specific document scope, never a different vehicle.
create or replace function private.dsafar_driver_document_status(p_driver uuid,p_vehicle uuid,p_type text)
returns text language sql stable security definer set search_path='' as $$
 select coalesce((select case when d.review_status='approved' and
  ((p_type in ('license','insurance','pollution','fitness','permit') and d.expires_at is null) or
   (d.expires_at is not null and d.expires_at<(now() at time zone 'Asia/Kolkata')::date)) then 'expired' else d.review_status end
  from public.driver_documents d where d.driver_id=p_driver and d.vehicle_id is not distinct from p_vehicle and d.document_type=p_type
  order by d.created_at desc,d.id desc limit 1),'missing');
$$;
revoke all on function private.dsafar_driver_document_status(uuid,uuid,text) from public,anon,authenticated;

-- Preserve existing JSON API keys for older APKs; extend exact per-vehicle checklist.
create or replace function public.admin_get_driver_approval_checklist(p_driver_id uuid)
returns jsonb language plpgsql stable security definer set search_path='public','private','pg_temp' as $$
declare v_result jsonb;
begin
 if auth.uid() is null or not private.admin_has_permission('driver_verification') then raise exception 'Driver verification permission required'; end if;
 select jsonb_build_object(
  'driver_status',dp.verification_status,'driver_review_note',dp.review_note,
  'documents', (select jsonb_object_agg(t,private.dsafar_driver_document_status(dp.user_id,null,t)) from unnest(array['identity','license','live_photo']) t)
   ||(select jsonb_object_agg(t,coalesce((select case when bool_and(private.dsafar_driver_document_status(dp.user_id,v.id,t)='approved') then 'approved' else 'incomplete' end from public.vehicles v where v.driver_id=dp.user_id),'missing')) from unnest(array['rc','pollution','insurance','fitness','permit']) t),
  'vehicles',coalesce((select jsonb_agg(jsonb_build_object('vehicle_id',v.id,'registration_number',v.registration_number,'category',v.category,'verification_status',v.verification_status,
    'documents',(select jsonb_object_agg(t,private.dsafar_driver_document_status(dp.user_id,v.id,t)) from unnest(array['rc','pollution','insurance','fitness','permit']) t)) order by v.created_at)
    from public.vehicles v where v.driver_id=dp.user_id),'[]'::jsonb),
  'document_review_notes',coalesce((select jsonb_object_agg(x.document_type,x.review_note) from (select distinct on(d.document_type) d.document_type,d.review_note from public.driver_documents d where d.driver_id=dp.user_id and d.vehicle_id is null order by d.document_type,d.created_at desc,d.id desc)x where x.review_note is not null),'{}'::jsonb),
  'approved_vehicles',(select count(*) from public.vehicles v where v.driver_id=dp.user_id and v.verification_status='approved'),
  'pending_vehicles',(select count(*) from public.vehicles v where v.driver_id=dp.user_id and v.verification_status='pending'),
  'vehicle_review_notes',coalesce((select jsonb_agg(jsonb_build_object('vehicle_id',v.id,'category',v.category,'registration_number',v.registration_number,'review_note',v.review_note)) from public.vehicles v where v.driver_id=dp.user_id and v.review_note is not null),'[]'::jsonb),
  'selected_districts',coalesce(dp.selected_districts,array[]::text[]),'selected_district_count',cardinality(coalesce(dp.selected_districts,array[]::text[])),
  'assigned_service_areas',cardinality(coalesce(dp.service_areas,array[]::uuid[])),
  'admin_assigned_service_areas',cardinality(coalesce(dp.admin_service_areas,array[]::uuid[])),
  'documents_current',private.driver_documents_are_current_v377(dp.user_id,now())
 ) into v_result from public.driver_profiles dp where dp.user_id=p_driver_id;
 if v_result is null then raise exception 'Driver profile not found'; end if;
 return v_result;
end $$;
-- New API keeps old pending-document RPC intact for already installed APKs.
create or replace function public.admin_list_pending_driver_documents_v2() returns setof jsonb
language plpgsql stable security definer set search_path='public','private','pg_temp' as $$
begin
 if auth.uid() is null or not private.admin_has_permission('driver_verification') then raise exception 'Driver verification permission required'; end if;
 return query select to_jsonb(d)||jsonb_build_object('vehicle_registration_number',v.registration_number,'vehicle_category',v.category)
 from public.driver_documents d left join public.vehicles v on v.id=d.vehicle_id and v.driver_id=d.driver_id
 where d.review_status='pending' order by d.created_at asc;
end $$;
revoke all on function public.admin_list_pending_driver_documents_v2() from public,anon,authenticated;
grant execute on function public.admin_list_pending_driver_documents_v2() to authenticated;
-- New booking/route gates: do not cancel or alter previously assigned ongoing rides.
create or replace function private.guard_driver_new_service_documents() returns trigger language plpgsql security definer set search_path='' as $$
declare d uuid; v uuid; at_time timestamptz;
begin
 if tg_table_name='bookings' then
  if new.driver_id is null then return new; end if;
  if tg_op='UPDATE' and new.driver_id is not distinct from old.driver_id and new.vehicle_id is not distinct from old.vehicle_id then return new; end if;
  d:=new.driver_id;v:=new.vehicle_id;at_time:=new.scheduled_at;
 elsif tg_table_name='shared_taxi_bookings' then
  select t.driver_id,t.vehicle_id,t.departure_at into d,v,at_time from public.shared_taxi_trips t where t.id=new.trip_id;
 else
  d:=new.driver_id;v:=new.vehicle_id;at_time:=new.departure_at;
 end if;
 if d is null or v is null or not exists(select 1 from public.vehicles x where x.id=v and x.driver_id=d and x.active and x.verification_status='approved')
 or not exists(select 1 from public.driver_profiles p where p.user_id=d and p.verification_status='approved')
 or not private.driver_documents_are_current_v377(d,greatest(now(),coalesce(at_time,now()))) then
  raise exception 'New trips and bookings require current approved documents and an approved active vehicle for the journey date';
 end if;
 return new;
end $$;
revoke all on function private.guard_driver_new_service_documents() from public,anon,authenticated;
create trigger trg_new_booking_driver_document_guard before insert or update of driver_id,vehicle_id on public.bookings for each row execute function private.guard_driver_new_service_documents();
create trigger trg_new_sharing_trip_driver_document_guard before insert on public.shared_taxi_trips for each row execute function private.guard_driver_new_service_documents();
create trigger trg_new_personal_route_driver_document_guard before insert on public.driver_personal_outstation_routes for each row execute function private.guard_driver_new_service_documents();
create trigger trg_new_sharing_booking_driver_document_guard before insert on public.shared_taxi_bookings for each row execute function private.guard_driver_new_service_documents();
commit;
