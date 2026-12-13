-- v87: Admin-only bulk terrain classification for selected active service areas.
CREATE OR REPLACE FUNCTION public.admin_bulk_set_service_area_terrain(
  p_area_ids uuid[],
  p_area_type text
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_requested integer;
  v_distinct integer;
  v_updated integer;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
    RAISE EXCEPTION 'Service area management permission required';
  END IF;
  IF p_area_type NOT IN ('hilly','plain') THEN
    RAISE EXCEPTION 'Area type must be hilly or plain';
  END IF;
  IF p_area_ids IS NULL OR cardinality(p_area_ids)=0 THEN
    RAISE EXCEPTION 'Select at least one service area';
  END IF;
  SELECT count(*),count(DISTINCT x) INTO v_requested,v_distinct
  FROM unnest(p_area_ids) AS x;
  IF v_requested <> v_distinct THEN
    RAISE EXCEPTION 'Duplicate service area IDs are not allowed';
  END IF;
  IF EXISTS (
    SELECT 1 FROM unnest(p_area_ids) AS x
    LEFT JOIN public.service_areas a ON a.id=x AND a.active=true
    WHERE a.id IS NULL
  ) THEN
    RAISE EXCEPTION 'One or more selected service areas are inactive or missing';
  END IF;
  UPDATE public.service_areas SET area_type=p_area_type
  WHERE id=ANY(p_area_ids) AND active=true;
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'service_area_terrain_bulk_updated','service_area_batch',NULL,
    jsonb_build_object('area_ids',p_area_ids,'area_type',p_area_type,'updated_count',v_updated));
  RETURN v_updated;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_bulk_set_service_area_terrain(uuid[],text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_bulk_set_service_area_terrain(uuid[],text) TO authenticated;
