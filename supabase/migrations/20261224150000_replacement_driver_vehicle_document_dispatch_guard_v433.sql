-- v433: Revalidate replacement-driver identity and exact vehicle documents at taxi dispatch.
-- Branch-only. Do NOT apply to Live Supabase without explicit user approval.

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
    VALUES ('rc'::text),('pollution'::text),('insurance'::text),('fitness'::text)
  ),
  latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id=p_registered_driver_id
      AND d.vehicle_id=p_vehicle_id
      AND d.document_type IN ('rc','pollution','insurance','fitness')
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
         OR (r.document_type IN ('pollution','insurance','fitness')
             AND (l.expires_at IS NULL
                  OR l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date))
    );
$function$;
REVOKE ALL ON FUNCTION public.replacement_vehicle_documents_are_current(uuid,uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.replacement_vehicle_documents_are_current(uuid,uuid,timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_is_authorized_vehicle_operator(
  p_driver_id uuid,
  p_vehicle_id uuid,
  p_at timestamptz DEFAULT now()
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id=p_vehicle_id
      AND v.active=true
      AND v.verification_status='approved'
      AND (
        (
          v.driver_id=p_driver_id
          AND public.driver_documents_are_current(p_driver_id,p_at)
        )
        OR EXISTS (
          SELECT 1
          FROM public.vehicle_driver_authorizations a
          JOIN public.vehicle_driver_change_requests r ON r.id=a.request_id
          WHERE a.vehicle_id=v.id
            AND a.registered_driver_id=v.driver_id
            AND a.replacement_driver_id=p_driver_id
            AND a.revoked_at IS NULL
            AND a.insurance_conditions_verified=true
            AND a.starts_at<=p_at AND a.ends_at>p_at
            AND r.status='approved'
            AND public.replacement_driver_documents_are_current(p_driver_id,p_at)
            AND public.replacement_vehicle_documents_are_current(v.driver_id,v.id,p_at)
        )
      )
  );
$function$;
REVOKE ALL ON FUNCTION public.driver_is_authorized_vehicle_operator(uuid,uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_is_authorized_vehicle_operator(uuid,uuid,timestamptz) TO authenticated;

-- Local dispatch must not filter a valid replacement driver using the registered
-- driver's global document set. The exact vehicle's documents are checked above.
DO $function$
DECLARE d text; old text; new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO d;

  old := 'where dp.verification_status=''approved'' and dp.online=true' || chr(10) ||
         '          and public.driver_documents_are_current(dp.user_id,now())';
  new := 'where dp.verification_status=''approved'' and dp.online=true' || chr(10) ||
         '          and (public.driver_documents_are_current(dp.user_id,now())' ||
         ' or public.driver_is_authorized_vehicle_operator(dp.user_id,v.id,v_booking.scheduled_at))';
  IF position(old in d)=0 THEN RAISE EXCEPTION 'Local dispatch candidate document guard anchor missing'; END IF;
  d:=replace(d,old,new);

  old := 'where dp.user_id=v_driver and dp.verification_status=''approved'' and dp.online=true' || chr(10) ||
         '        and public.driver_documents_are_current(dp.user_id,now())';
  new := 'where dp.user_id=v_driver and dp.verification_status=''approved'' and dp.online=true' || chr(10) ||
         '        and (public.driver_documents_are_current(dp.user_id,now())' ||
         ' or public.driver_is_authorized_vehicle_operator(v_driver,v.id,v_booking.scheduled_at))';
  IF position(old in d)=0 THEN RAISE EXCEPTION 'Local dispatch final document guard anchor missing'; END IF;
  d:=replace(d,old,new);

  EXECUTE d;
END
$function$;
