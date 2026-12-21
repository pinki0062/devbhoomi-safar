-- Complete the v316 Service Area Polygon write contract on schemas where
-- service_areas predates updated_at. Keep the boundary edit auditable.
ALTER TABLE public.service_areas
  ADD COLUMN IF NOT EXISTS boundary_geojson jsonb;

ALTER TABLE public.service_areas
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

CREATE OR REPLACE FUNCTION public.admin_owner_set_service_area_boundary(
  p_area_id uuid,
  p_boundary_geojson jsonb
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
    RAISE EXCEPTION 'Service area management permission required' USING errcode = '42501';
  END IF;

  IF p_area_id IS NULL OR p_boundary_geojson IS NULL
     OR NOT public.service_area_polygon_is_valid(p_boundary_geojson) THEN
    RAISE EXCEPTION 'A valid closed GeoJSON Polygon boundary is required' USING errcode = '22023';
  END IF;

  UPDATE public.service_areas
     SET boundary_geojson = p_boundary_geojson,
         updated_at = now()
   WHERE id = p_area_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Service area not found' USING errcode = 'P0002';
  END IF;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (
    auth.uid(),
    'service_area_boundary_updated',
    'service_area',
    p_area_id,
    jsonb_build_object(
      'boundary_configured', true,
      'geometry_type', 'Polygon',
      'ring_count', jsonb_array_length(p_boundary_geojson->'coordinates'),
      'outer_ring_coordinate_count', jsonb_array_length(p_boundary_geojson->'coordinates'->0)
    )
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_owner_set_service_area_boundary(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_owner_set_service_area_boundary(uuid,jsonb) TO authenticated;
