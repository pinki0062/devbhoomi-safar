CREATE OR REPLACE FUNCTION public.admin_get_driver_approval_checklist(p_driver_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_result jsonb;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 SELECT jsonb_build_object(
  'driver_status',dp.verification_status,'driver_review_note',dp.review_note,
  'documents',jsonb_build_object(
   'license',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='license' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
   'rc',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='rc' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
   'identity',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='identity' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing')),
  'document_review_notes',COALESCE((SELECT jsonb_object_agg(x.document_type,x.review_note) FROM (SELECT DISTINCT ON(d.document_type) d.document_type,d.review_note FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type IN('license','rc','identity') ORDER BY d.document_type,d.created_at DESC,d.id DESC) x WHERE x.review_note IS NOT NULL),'{}'::jsonb),
  'approved_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='approved'),
  'pending_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='pending'),
  'vehicle_review_notes',COALESCE((SELECT jsonb_agg(jsonb_build_object('vehicle_id',v.id,'category',v.category,'registration_number',v.registration_number,'review_note',v.review_note)) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.review_note IS NOT NULL),'[]'::jsonb),
  'assigned_service_areas',cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])),
  'admin_assigned_service_areas',cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))
 ) INTO v_result FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id;
 IF v_result IS NULL THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
 RETURN v_result;
END; $function$;
REVOKE ALL ON FUNCTION public.admin_get_driver_approval_checklist(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_driver_approval_checklist(uuid) TO authenticated;
