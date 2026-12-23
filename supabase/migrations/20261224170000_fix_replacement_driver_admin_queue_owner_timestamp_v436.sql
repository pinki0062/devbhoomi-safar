-- v436: Correct the Admin replacement-driver queue owner-consent column mapping.
-- Branch-only. Do NOT apply to Live/Production Supabase without explicit approval.
-- v420 stores the approval timestamp as owner_approved_at; the v423 queue
-- incorrectly referenced owner_consent_at, which does not exist on the request table.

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
