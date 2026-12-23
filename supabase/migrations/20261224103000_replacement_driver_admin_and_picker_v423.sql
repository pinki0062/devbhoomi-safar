-- v423: Secure Admin review queue and approved replacement-driver picker.
-- Branch-only migration. Production deployment requires explicit approval.
CREATE OR REPLACE FUNCTION public.driver_search_approved_replacement_candidates(p_phone text)
RETURNS TABLE(driver_id uuid, full_name text, phone text)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF length(regexp_replace(coalesce(p_phone,''),'\\D','','g')) < 10 THEN RETURN; END IF;
 RETURN QUERY
 SELECT dp.user_id,pr.full_name,pr.phone
 FROM public.driver_profiles dp JOIN public.profiles pr ON pr.id=dp.user_id
 WHERE dp.verification_status='approved'
   AND regexp_replace(coalesce(pr.phone,''),'\\D','','g')=right(regexp_replace(p_phone,'\\D','','g'),10)
   AND dp.user_id<>auth.uid()
 LIMIT 5;
END $$;
REVOKE ALL ON FUNCTION public.driver_search_approved_replacement_candidates(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_search_approved_replacement_candidates(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_vehicle_driver_change_requests()
RETURNS TABLE(
 request_id uuid, vehicle_id uuid, registration_number text, registered_driver_id uuid,
 replacement_driver_id uuid, replacement_driver_name text, replacement_driver_phone text,
 absence_reason text, starts_at timestamptz, ends_at timestamptz, request_status text,
 owner_consent_at timestamptz, admin_note text, insurance_conditions_verified boolean
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
   RAISE EXCEPTION 'Admin permission required';
 END IF;
 RETURN QUERY
 SELECT r.id,r.vehicle_id,v.registration_number,r.registered_driver_id,
   r.replacement_driver_id,pr.full_name,pr.phone,r.absence_reason,r.starts_at,r.ends_at,
   r.status,r.owner_consent_at,r.admin_note,coalesce(a.insurance_conditions_verified,false)
 FROM public.vehicle_driver_change_requests r
 JOIN public.vehicles v ON v.id=r.vehicle_id
 JOIN public.profiles pr ON pr.id=r.replacement_driver_id
 LEFT JOIN public.vehicle_driver_authorizations a ON a.request_id=r.id
 ORDER BY CASE WHEN r.status IN ('pending_owner','pending_admin') THEN 0 ELSE 1 END,
          r.created_at DESC
 LIMIT 200;
END $$;
REVOKE ALL ON FUNCTION public.admin_list_vehicle_driver_change_requests() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_vehicle_driver_change_requests() TO authenticated;
