BEGIN;
-- Remove legacy Deposit approval logic from Vehicle Owner review.
CREATE OR REPLACE FUNCTION public.admin_review_vehicle_owner(p_user_id uuid, p_status text, p_note text DEFAULT NULL::text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid status';
  END IF;
  IF p_status='rejected' AND length(trim(coalesce(p_note,'')))<5 THEN
    RAISE EXCEPTION 'Reject reason is required';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.vehicle_owner_profiles WHERE user_id=p_user_id) THEN
    RAISE EXCEPTION 'Vehicle owner profile not found';
  END IF;
  UPDATE public.vehicle_owner_profiles
    SET verification_status=p_status, review_note=left(nullif(trim(p_note),''),500), updated_at=now()
    WHERE user_id=p_user_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
    VALUES(auth.uid(),'vehicle_owner_'||p_status,'vehicle_owner',p_user_id,
      jsonb_build_object('review_note',p_note,'security_deposit_required',false));
  RETURN true;
END;
$function$;
REVOKE EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid,text,text) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.customer_set_sharing_home_pickup_distance(uuid,numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_set_sharing_home_pickup_distance(uuid,numeric) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.driver_decide_sharing_home_pickup(uuid,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_decide_sharing_home_pickup(uuid,boolean) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.driver_list_pending_home_pickups() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_list_pending_home_pickups() TO authenticated;
REVOKE ALL ON FUNCTION public.admin_record_partner_security_deposit(uuid,text,numeric,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_my_partner_security_status() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric,numeric) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric) FROM PUBLIC, anon, authenticated;
COMMIT;
