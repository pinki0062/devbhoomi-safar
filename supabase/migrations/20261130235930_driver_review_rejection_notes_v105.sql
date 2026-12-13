ALTER TABLE public.driver_profiles ADD COLUMN IF NOT EXISTS review_note text;
ALTER TABLE public.driver_documents ADD COLUMN IF NOT EXISTS review_note text;
ALTER TABLE public.vehicles ADD COLUMN IF NOT EXISTS review_note text;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='driver_profiles_review_note_length_check') THEN
    ALTER TABLE public.driver_profiles ADD CONSTRAINT driver_profiles_review_note_length_check
      CHECK (review_note IS NULL OR char_length(review_note) <= 500);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='driver_documents_review_note_length_check') THEN
    ALTER TABLE public.driver_documents ADD CONSTRAINT driver_documents_review_note_length_check
      CHECK (review_note IS NULL OR char_length(review_note) <= 500);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='vehicles_review_note_length_check') THEN
    ALTER TABLE public.vehicles ADD CONSTRAINT vehicles_review_note_length_check
      CHECK (review_note IS NULL OR char_length(review_note) <= 500);
  END IF;
END $$;

DROP FUNCTION IF EXISTS public.admin_set_driver_status(uuid,text);
CREATE FUNCTION public.admin_set_driver_status(p_driver_id uuid, p_status text, p_review_note text DEFAULT NULL)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE
  v_old_status text;
  v_missing text[] := ARRAY[]::text[];
  v_doc_type text;
  v_doc_status text;
  v_note text := NULLIF(trim(p_review_note),'');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid driver or status';
  END IF;
  IF p_status='rejected' AND v_note IS NULL THEN
    RAISE EXCEPTION 'Driver rejection reason is required';
  END IF;
  SELECT verification_status INTO v_old_status FROM public.driver_profiles
  WHERE user_id=p_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;

  IF p_status='approved' THEN
    FOREACH v_doc_type IN ARRAY ARRAY['license','rc','identity'] LOOP
      SELECT d.review_status INTO v_doc_status FROM public.driver_documents d
      WHERE d.driver_id=p_driver_id AND d.document_type=v_doc_type
      ORDER BY d.created_at DESC,d.id DESC LIMIT 1;
      IF v_doc_status IS DISTINCT FROM 'approved' THEN
        v_missing := array_append(v_missing,v_doc_type);
      END IF;
    END LOOP;
    IF NOT EXISTS (SELECT 1 FROM public.vehicles v
      WHERE v.driver_id=p_driver_id AND v.verification_status='approved') THEN
      v_missing := array_append(v_missing,'approved_vehicle');
    END IF;
    IF cardinality(v_missing)>0 THEN
      RAISE EXCEPTION 'Driver cannot be approved. Latest required documents/vehicle not approved: %',array_to_string(v_missing,', ');
    END IF;
  END IF;

  UPDATE public.driver_profiles SET verification_status=p_status,online=false,
    review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END
  WHERE user_id=p_driver_id;
  UPDATE public.vehicles SET active=(p_status='approved' AND verification_status='approved')
  WHERE driver_id=p_driver_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,
      'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END,
      'approval_requires_latest_documents',ARRAY['license','rc','identity'],
      'approval_requires_approved_vehicle',true));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_set_driver_status(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text,text) TO authenticated;

DROP FUNCTION IF EXISTS public.admin_review_driver_document(uuid,text);
CREATE FUNCTION public.admin_review_driver_document(p_document_id uuid,p_status text,p_review_note text DEFAULT NULL)
RETURNS public.driver_documents
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_row public.driver_documents; v_note text := NULLIF(trim(p_review_note),'');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Not authorized to review driver documents';
  END IF;
  IF p_status NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid document status'; END IF;
  IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Document rejection reason is required'; END IF;
  UPDATE public.driver_documents SET review_status=p_status,reviewed_by=auth.uid(),
    review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END
  WHERE id=p_document_id AND review_status='pending' RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'Pending driver document not found'; END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_document_'||p_status,'driver_document',v_row.id,
    jsonb_build_object('driver_id',v_row.driver_id,'document_type',v_row.document_type,
      'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END));
  RETURN v_row;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_review_driver_document(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_document(uuid,text,text) TO authenticated;

DROP FUNCTION IF EXISTS public.admin_review_driver_vehicle(uuid,text);
CREATE FUNCTION public.admin_review_driver_vehicle(p_vehicle_id uuid,p_status text,p_review_note text DEFAULT NULL)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_driver_id uuid; v_note text := NULLIF(trim(p_review_note),'');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_vehicle_id IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Invalid vehicle or status';
  END IF;
  IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Vehicle rejection reason is required'; END IF;
  UPDATE public.vehicles SET verification_status=p_status,active=(p_status='approved'),
    review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END
  WHERE id=p_vehicle_id AND verification_status='pending' RETURNING driver_id INTO v_driver_id;
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Pending driver vehicle not found'; END IF;
  IF p_status='rejected' AND NOT EXISTS (SELECT 1 FROM public.vehicles
    WHERE driver_id=v_driver_id AND active=true AND verification_status='approved') THEN
    UPDATE public.driver_profiles SET online=false WHERE user_id=v_driver_id;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_vehicle_'||p_status,'vehicle',p_vehicle_id,
    jsonb_build_object('driver_id',v_driver_id,'verification_status',p_status,
      'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_review_driver_vehicle(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_vehicle(uuid,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_get_driver_approval_checklist(p_driver_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  SELECT jsonb_build_object(
    'driver_status',dp.verification_status,'driver_review_note',dp.review_note,
    'documents',jsonb_build_object(
      'license',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='license' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
      'rc',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='rc' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing'),
      'identity',COALESCE((SELECT d.review_status FROM public.driver_documents d WHERE d.driver_id=dp.user_id AND d.document_type='identity' ORDER BY d.created_at DESC,d.id DESC LIMIT 1),'missing')),
    'document_review_notes',COALESCE((SELECT jsonb_object_agg(x.document_type,x.review_note) FROM (
      SELECT DISTINCT ON (d.document_type) d.document_type,d.review_note FROM public.driver_documents d
      WHERE d.driver_id=dp.user_id AND d.document_type IN ('license','rc','identity')
      ORDER BY d.document_type,d.created_at DESC,d.id DESC) x WHERE x.review_note IS NOT NULL),'{}'::jsonb),
    'approved_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='approved'),
    'pending_vehicles',(SELECT count(*) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.verification_status='pending'),
    'vehicle_review_notes',COALESCE((SELECT jsonb_agg(jsonb_build_object('vehicle_id',v.id,'category',v.category,'registration_number',v.registration_number,'review_note',v.review_note)) FROM public.vehicles v WHERE v.driver_id=dp.user_id AND v.review_note IS NOT NULL),'[]'::jsonb),
    'assigned_service_areas',cardinality(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END)
  ) INTO v_result FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id;
  IF v_result IS NULL THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_driver_approval_checklist(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_driver_approval_checklist(uuid) TO authenticated;
