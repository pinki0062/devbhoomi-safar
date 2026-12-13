-- v306: Admin-only vehicle RTO fare classification.
ALTER TABLE public.vehicles
  ADD COLUMN IF NOT EXISTS rto_fare_category text,
  ADD COLUMN IF NOT EXISTS ac_type text NOT NULL DEFAULT 'non_ac';

ALTER TABLE public.vehicles DROP CONSTRAINT IF EXISTS vehicles_rto_fare_category_check;
ALTER TABLE public.vehicles ADD CONSTRAINT vehicles_rto_fare_category_check
  CHECK (rto_fare_category IS NULL OR rto_fare_category IN ('sadharan','deluxe','luxury','super_luxury'));
ALTER TABLE public.vehicles DROP CONSTRAINT IF EXISTS vehicles_ac_type_check;
ALTER TABLE public.vehicles ADD CONSTRAINT vehicles_ac_type_check
  CHECK (ac_type IN ('ac','non_ac','not_applicable'));

CREATE OR REPLACE FUNCTION public.admin_set_vehicle_fare_class(
  p_vehicle_id uuid, p_fare_category text, p_ac_type text
) RETURNS public.vehicles
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v public.vehicles%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_devbhoomi_admin() THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF p_fare_category NOT IN ('sadharan','deluxe','luxury','super_luxury') THEN
    RAISE EXCEPTION 'Invalid RTO fare category';
  END IF;
  IF p_ac_type NOT IN ('ac','non_ac','not_applicable') THEN
    RAISE EXCEPTION 'Invalid AC type';
  END IF;
  IF p_fare_category IN ('luxury','super_luxury') AND p_ac_type <> 'not_applicable' THEN
    RAISE EXCEPTION 'AC/Non-AC is not applicable for this RTO fare category';
  END IF;
  UPDATE public.vehicles SET rto_fare_category=p_fare_category, ac_type=p_ac_type
    WHERE id=p_vehicle_id RETURNING * INTO v;
  IF NOT FOUND THEN RAISE EXCEPTION 'Vehicle not found'; END IF;
  RETURN v;
END; $$;
REVOKE ALL ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) TO authenticated;
