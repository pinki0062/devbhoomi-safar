-- v106: notify drivers after Admin review actions. Existing permission checks,
-- SECURITY DEFINER search_path, audit events and approval gates are preserved.
CREATE OR REPLACE FUNCTION public.admin_set_driver_status(p_driver_id uuid, p_status text, p_review_note text DEFAULT NULL::text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_old_status text; v_missing text[]:=ARRAY[]::text[]; v_doc_type text; v_doc_status text; v_note text:=NULLIF(trim(p_review_note),''); v_title text; v_body text;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN RAISE EXCEPTION 'Invalid driver or status'; END IF;
 IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Driver rejection reason is required'; END IF;
 SELECT verification_status INTO v_old_status FROM public.driver_profiles WHERE user_id=p_driver_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
 IF p_status='approved' THEN
  FOREACH v_doc_type IN ARRAY ARRAY['license','rc','identity'] LOOP
   SELECT d.review_status INTO v_doc_status FROM public.driver_documents d WHERE d.driver_id=p_driver_id AND d.document_type=v_doc_type ORDER BY d.created_at DESC,d.id DESC LIMIT 1;
   IF v_doc_status IS DISTINCT FROM 'approved' THEN v_missing:=array_append(v_missing,v_doc_type); END IF;
  END LOOP;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.driver_id=p_driver_id AND v.verification_status='approved') THEN v_missing:=array_append(v_missing,'approved_vehicle'); END IF;
  IF cardinality(v_missing)>0 THEN RAISE EXCEPTION 'Driver cannot be approved. Latest required documents/vehicle not approved: %',array_to_string(v_missing,', '); END IF;
 END IF;
 UPDATE public.driver_profiles SET verification_status=p_status,online=false,review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END WHERE user_id=p_driver_id;
 UPDATE public.vehicles SET active=(p_status='approved' AND verification_status='approved') WHERE driver_id=p_driver_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,jsonb_build_object('old_status',v_old_status,'new_status',p_status,'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END,'approval_requires_latest_documents',ARRAY['license','rc','identity'],'approval_requires_approved_vehicle',true));
 v_title:=CASE p_status WHEN 'approved' THEN 'Driver application approved | आवेदन स्वीकृत' WHEN 'rejected' THEN 'Driver application rejected | आवेदन अस्वीकृत' ELSE 'Driver account suspended | खाता निलंबित' END;
 v_body:=CASE p_status WHEN 'approved' THEN 'Your driver application is approved. You can go online when an approved active vehicle is available. | आपका ड्राइवर आवेदन स्वीकृत है।' WHEN 'rejected' THEN 'Your driver application was rejected. Reason: '||v_note||' | कारण: '||v_note ELSE 'Your driver account has been suspended. Contact support for help. | सहायता के लिए सपोर्ट से संपर्क करें।' END;
 INSERT INTO public.notifications(user_id,title,body) VALUES(p_driver_id,v_title,v_body);
 RETURN true;
END; $function$;

CREATE OR REPLACE FUNCTION public.admin_review_driver_document(p_document_id uuid, p_status text, p_review_note text DEFAULT NULL::text)
RETURNS public.driver_documents LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_row public.driver_documents; v_note text:=NULLIF(trim(p_review_note),''); v_title text; v_body text;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Not authorized to review driver documents'; END IF;
 IF p_status NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid document status'; END IF;
 IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Document rejection reason is required'; END IF;
 UPDATE public.driver_documents SET review_status=p_status,reviewed_by=auth.uid(),review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END WHERE id=p_document_id AND review_status='pending' RETURNING * INTO v_row;
 IF v_row.id IS NULL THEN RAISE EXCEPTION 'Pending driver document not found'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_document_'||p_status,'driver_document',v_row.id,jsonb_build_object('driver_id',v_row.driver_id,'document_type',v_row.document_type,'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END));
 v_title:=CASE p_status WHEN 'approved' THEN 'Driver document approved | दस्तावेज़ स्वीकृत' ELSE 'Driver document rejected | दस्तावेज़ अस्वीकृत' END;
 v_body:=CASE p_status WHEN 'approved' THEN 'Your '||v_row.document_type||' document is approved. | आपका दस्तावेज़ स्वीकृत है।' ELSE 'Your '||v_row.document_type||' document was rejected. Upload a corrected copy. Reason: '||v_note||' | सही दस्तावेज़ दोबारा अपलोड करें। कारण: '||v_note END;
 INSERT INTO public.notifications(user_id,title,body) VALUES(v_row.driver_id,v_title,v_body);
 RETURN v_row;
END; $function$;

CREATE OR REPLACE FUNCTION public.admin_review_driver_vehicle(p_vehicle_id uuid, p_status text, p_review_note text DEFAULT NULL::text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_driver_id uuid; v_note text:=NULLIF(trim(p_review_note),''); v_title text; v_body text;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 IF p_vehicle_id IS NULL OR p_status NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid vehicle or status'; END IF;
 IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Vehicle rejection reason is required'; END IF;
 UPDATE public.vehicles SET verification_status=p_status,active=(p_status='approved'),review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END WHERE id=p_vehicle_id AND verification_status='pending' RETURNING driver_id INTO v_driver_id;
 IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Pending driver vehicle not found'; END IF;
 IF p_status='rejected' AND NOT EXISTS(SELECT 1 FROM public.vehicles WHERE driver_id=v_driver_id AND active=true AND verification_status='approved') THEN UPDATE public.driver_profiles SET online=false WHERE user_id=v_driver_id; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_vehicle_'||p_status,'vehicle',p_vehicle_id,jsonb_build_object('driver_id',v_driver_id,'verification_status',p_status,'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END));
 v_title:=CASE p_status WHEN 'approved' THEN 'Vehicle approved | वाहन स्वीकृत' ELSE 'Vehicle rejected | वाहन अस्वीकृत' END;
 v_body:=CASE p_status WHEN 'approved' THEN 'Your vehicle has been approved. | आपका वाहन स्वीकृत है।' ELSE 'Your vehicle was rejected. Please contact support or submit corrected vehicle details. Reason: '||v_note||' | कारण: '||v_note END;
 INSERT INTO public.notifications(user_id,title,body) VALUES(v_driver_id,v_title,v_body);
 RETURN true;
END; $function$;
