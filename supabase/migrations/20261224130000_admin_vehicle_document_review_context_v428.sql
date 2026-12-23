-- v428: Show vehicle association and expiry context in Admin review.
-- Branch-only. Do not apply to Live Supabase without explicit approval.

DROP FUNCTION IF EXISTS public.admin_list_pending_driver_documents();
CREATE FUNCTION public.admin_list_pending_driver_documents()
RETURNS TABLE(
  id uuid,
  driver_id uuid,
  document_type text,
  storage_path text,
  review_status text,
  created_at timestamptz,
  vehicle_id uuid,
  vehicle_registration_number text,
  vehicle_category text,
  expires_at date,
  ocr_text text,
  ocr_registration_number text,
  ocr_passenger_capacity integer,
  ocr_engine text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
  SELECT d.id,d.driver_id,d.document_type,d.storage_path,d.review_status,d.created_at,
         d.vehicle_id,v.registration_number,v.category,d.expires_at,
         d.ocr_text,d.ocr_registration_number,d.ocr_passenger_capacity,d.ocr_engine
  FROM public.driver_documents d
  LEFT JOIN public.vehicles v ON v.id=d.vehicle_id AND v.driver_id=d.driver_id
  WHERE d.review_status='pending'
    AND private.admin_has_permission('driver_verification')
  ORDER BY d.created_at ASC;
$function$;
REVOKE ALL ON FUNCTION public.admin_list_pending_driver_documents() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_pending_driver_documents() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_driver_approval_checklist(p_driver_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;

  SELECT jsonb_build_object(
    'driver_status',dp.verification_status,
    'driver_review_note',dp.review_note,
    'documents',jsonb_build_object(
      'identity',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id IS NULL AND d.document_type='identity' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
      'license',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id IS NULL AND d.document_type='license' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
      'live_photo',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id IS NULL AND d.document_type='live_photo' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing')
    ),
    'vehicles',(SELECT COALESCE(jsonb_agg(jsonb_build_object(
       'vehicle_id',v.id,
       'registration_number',v.registration_number,
       'category',v.category,
       'documents',jsonb_build_object(
         'rc',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id=v.id AND d.document_type='rc' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
         'pollution',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id=v.id AND d.document_type='pollution' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
         'insurance',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id=v.id AND d.document_type='insurance' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
         'fitness',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.vehicle_id=v.id AND d.document_type='fitness' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing')
       )
    ) ORDER BY v.created_at DESC),'[]'::jsonb) FROM public.vehicles v WHERE v.driver_id=dp.user_id),
    'approved_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='approved'),
    'pending_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='pending'),
    'vehicle_review_notes',COALESCE((SELECT jsonb_agg(jsonb_build_object('vehicle_id',v.id,'category',v.category,'registration_number',v.registration_number,'review_note',v.review_note)) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.review_note IS NOT NULL),'[]'::jsonb),
    'assigned_service_areas',cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])),
    'admin_assigned_service_areas',cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))
  ) INTO v_result
  FROM public.driver_profiles dp
  WHERE dp.user_id=p_driver_id;

  IF v_result IS NULL THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
  RETURN v_result;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_get_driver_approval_checklist(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_driver_approval_checklist(uuid) TO authenticated;
