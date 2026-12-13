-- Auto bookings require an active pickup locality with Auto enabled.
DROP POLICY IF EXISTS "Customers can create own pending bookings" ON public.bookings;
CREATE POLICY "Customers can create own pending bookings" ON public.bookings
FOR INSERT TO authenticated
WITH CHECK (
  customer_id = (SELECT auth.uid()) AND driver_id IS NULL AND status = 'pending'
  AND fare_quote IS NULL AND final_fare IS NULL
  AND (lower(coalesce(vehicle_category,'')) <> 'auto' OR EXISTS (
    SELECT 1 FROM public.service_areas sa WHERE sa.active = true AND sa.local_auto_enabled = true
      AND lower(coalesce(pickup,'')) LIKE '%' || lower(sa.locality) || '%'
  ))
);

CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_driver_id uuid := auth.uid(); v_category text; v_vehicle_id uuid;
BEGIN
 IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver_id AND verification_status='approved' AND online=true) THEN
   RAISE EXCEPTION 'Only approved and online drivers can accept rides';
 END IF;
 SELECT vehicle_category INTO v_category FROM public.bookings
 WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
 SELECT id INTO v_vehicle_id FROM public.vehicles WHERE driver_id=v_driver_id AND active=true
   AND (v_category IS NULL OR lower(category)=lower(v_category)) ORDER BY created_at ASC LIMIT 1;
 IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
 WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object('vehicle_id',v_vehicle_id));
 RETURN true;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;
