-- v407: Notify the Customer when a Driver-specific Local Taxi fare needs approval,
-- and count the new customer-response outcomes in dispatch reporting.

DO $$
DECLARE v_def text; v_anchor text; v_patch text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_anchor := '      INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)' || chr(10) ||
    '      VALUES(p_booking_id,v_driver_id,''local_fare_confirmation_requested'',';
  v_patch := '      INSERT INTO public.notifications(user_id,title,body)' || chr(10) ||
    '      SELECT customer_id,''Local Taxi Fare Confirmation / किराया मंजूरी जरूरी है'',' ||
    '        ''Driver के वास्तविक वाहन RTO वर्ग के अनुसार किराया बदला है। History में जाकर स्वीकार या अस्वीकार करें।''' || chr(10) ||
    '      FROM public.bookings WHERE id=p_booking_id;' || chr(10) || v_anchor;
  IF position(v_anchor in v_def)=0 THEN RAISE EXCEPTION 'Fare confirmation notification anchor not found'; END IF;
  v_def:=replace(v_def,v_anchor,v_patch);
  EXECUTE v_def;
END $$;

CREATE OR REPLACE FUNCTION public.driver_get_my_local_taxi_dispatch_stats()
RETURNS TABLE(accepted_rides bigint,passed_offers bigint,timed_out_offers bigint,total_offers bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=auth.uid()) THEN
    RAISE EXCEPTION 'Driver profile required';
  END IF;
  RETURN QUERY
  SELECT
    count(*) FILTER(WHERE a.response='accepted'),
    count(*) FILTER(WHERE a.response='passed'),
    count(*) FILTER(WHERE a.response IN ('timed_out','customer_timeout')),
    count(*) FILTER(WHERE a.response IN ('offered','passed','timed_out','accepted','customer_declined','customer_timeout'))
  FROM public.taxi_local_dispatch_attempts a
  WHERE a.driver_id=auth.uid();
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_local_taxi_dispatch_stats()
RETURNS TABLE(driver_id uuid,driver_name text,driver_phone text,accepted_rides bigint,passed_offers bigint,timed_out_offers bigint,total_offers bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('reports') THEN
    RAISE EXCEPTION 'Reports permission required';
  END IF;
  RETURN QUERY
  SELECT dp.user_id,coalesce(p.full_name,'—'),coalesce(p.phone,'—'),
    count(a.id) FILTER(WHERE a.response='accepted'),
    count(a.id) FILTER(WHERE a.response='passed'),
    count(a.id) FILTER(WHERE a.response IN ('timed_out','customer_timeout')),
    count(a.id) FILTER(WHERE a.response IN ('offered','passed','timed_out','accepted','customer_declined','customer_timeout'))
  FROM public.driver_profiles dp
  LEFT JOIN public.profiles p ON p.id=dp.user_id
  LEFT JOIN public.taxi_local_dispatch_attempts a ON a.driver_id=dp.user_id
  GROUP BY dp.user_id,p.full_name,p.phone
  ORDER BY count(a.id) FILTER(WHERE a.response='accepted') DESC,
           count(a.id) DESC,coalesce(p.full_name,'') ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.driver_get_my_local_taxi_dispatch_stats() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_get_my_local_taxi_dispatch_stats() TO authenticated;
REVOKE ALL ON FUNCTION public.admin_list_local_taxi_dispatch_stats() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_local_taxi_dispatch_stats() TO authenticated;
