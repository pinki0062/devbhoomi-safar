-- Allow either the existing Booking Management or Tourism Management
-- permission for the Tour Packages Admin section, matching the UI permission map.
-- No customer-facing or production data is changed by this migration.

CREATE OR REPLACE FUNCTION public.admin_list_tour_packages()
RETURNS SETOF public.tour_packages
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private'
AS $function$
BEGIN
  IF auth.uid() IS NULL
     OR NOT (
       private.admin_has_permission('booking_management')
       OR private.admin_has_permission('tourism_management')
     ) THEN
    RAISE EXCEPTION 'Tour package management permission required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT *
  FROM public.tour_packages
  ORDER BY created_at DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_save_tour_package(
  p_package_id uuid,
  p_title text,
  p_description text,
  p_adult_price numeric,
  p_child_price numeric,
  p_duration_days integer,
  p_itinerary jsonb,
  p_inclusions jsonb,
  p_exclusions jsonb
)
RETURNS public.tour_packages
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private'
AS $function$
DECLARE
  v_row public.tour_packages;
BEGIN
  IF auth.uid() IS NULL
     OR NOT (
       private.admin_has_permission('booking_management')
       OR private.admin_has_permission('tourism_management')
     ) THEN
    RAISE EXCEPTION 'Tour package management permission required'
      USING ERRCODE = '42501';
  END IF;

  IF nullif(trim(p_title),'') IS NULL
     OR p_adult_price < 0
     OR p_child_price < 0
     OR p_duration_days < 1 THEN
    RAISE EXCEPTION 'Valid title, non-negative adult/child prices and duration are required';
  END IF;

  IF jsonb_typeof(coalesce(p_itinerary,'[]'::jsonb)) <> 'array'
     OR jsonb_typeof(coalesce(p_inclusions,'[]'::jsonb)) <> 'array'
     OR jsonb_typeof(coalesce(p_exclusions,'[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'Itinerary, inclusions and exclusions must be JSON arrays';
  END IF;

  IF p_package_id IS NULL THEN
    INSERT INTO public.tour_packages(
      title,description,adult_price,child_price,price,duration_days,
      itinerary,inclusions,exclusions,active,approval_status
    )
    VALUES(
      trim(p_title),p_description,p_adult_price,p_child_price,p_adult_price,
      p_duration_days,coalesce(p_itinerary,'[]'::jsonb),
      coalesce(p_inclusions,'[]'::jsonb),coalesce(p_exclusions,'[]'::jsonb),
      false,'pending'
    )
    RETURNING * INTO v_row;
  ELSE
    UPDATE public.tour_packages
    SET title=trim(p_title),
        description=p_description,
        adult_price=p_adult_price,
        child_price=p_child_price,
        price=p_adult_price,
        duration_days=p_duration_days,
        itinerary=coalesce(p_itinerary,'[]'::jsonb),
        inclusions=coalesce(p_inclusions,'[]'::jsonb),
        exclusions=coalesce(p_exclusions,'[]'::jsonb),
        active=false,
        approval_status='pending'
    WHERE id=p_package_id
    RETURNING * INTO v_row;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Tour package not found';
    END IF;
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(
    auth.uid(),
    'admin_save_tour_package',
    'tour_package',
    v_row.id,
    jsonb_build_object('title',v_row.title,'approval_status','pending')
  );

  RETURN v_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_tour_package_status(
  p_package_id uuid,
  p_approval_status text,
  p_active boolean
)
RETURNS public.tour_packages
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private'
AS $function$
DECLARE
  v_row public.tour_packages;
BEGIN
  IF auth.uid() IS NULL
     OR NOT (
       private.admin_has_permission('booking_management')
       OR private.admin_has_permission('tourism_management')
     ) THEN
    RAISE EXCEPTION 'Tour package management permission required'
      USING ERRCODE = '42501';
  END IF;

  IF p_approval_status NOT IN ('approved','rejected','pending') THEN
    RAISE EXCEPTION 'Invalid approval status';
  END IF;

  UPDATE public.tour_packages
  SET approval_status=p_approval_status,
      active=(p_active AND p_approval_status='approved')
  WHERE id=p_package_id
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Tour package not found';
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(
    auth.uid(),
    'admin_set_tour_package_status',
    'tour_package',
    v_row.id,
    jsonb_build_object('approval_status',v_row.approval_status,'active',v_row.active)
  );

  RETURN v_row;
END;
$function$;
