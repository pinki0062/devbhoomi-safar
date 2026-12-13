-- Permission-checked list RPCs used by the Expo Admin screens.
-- They allow authorized Operators to see inactive admin records without
-- granting broad SELECT policies on the underlying tables.
CREATE OR REPLACE FUNCTION public.admin_list_ads()
RETURNS SETOF public.ads
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
   RAISE EXCEPTION 'Advertisement permission required';
 END IF;
 RETURN QUERY SELECT * FROM public.ads ORDER BY created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_fare_rules()
RETURNS SETOF public.fare_rules
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
   RAISE EXCEPTION 'Fare management permission required';
 END IF;
 RETURN QUERY SELECT * FROM public.fare_rules ORDER BY created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_service_areas()
RETURNS SETOF public.service_areas
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
   RAISE EXCEPTION 'Service area management permission required';
 END IF;
 RETURN QUERY SELECT * FROM public.service_areas ORDER BY district, locality;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_ads() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_list_fare_rules() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_list_service_areas() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_ads() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_fare_rules() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_service_areas() TO authenticated;
