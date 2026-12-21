-- Align Admin approval RPC review-note behavior with the current app client.
-- Preserve every existing server-side approval safeguard.
-- Source-only migration. Do not apply to any live database without explicit approval.

CREATE OR REPLACE FUNCTION public.admin_set_driver_status(
  p_driver_id uuid, p_status text, p_review_note text DEFAULT NULL
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE
  v_old_status text;
  v_missing text[] := ARRAY[]::text[];
  v_doc_type text;
  v_doc_status text;
  v_note text := NULLIF(btrim(coalesce(p_review_note, '')), '');
  v_title text;
  v_body text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_driver_id IS NULL OR p_status IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid driver or status';
  END IF;
  IF p_status IN ('rejected','suspended') AND v_note IS NULL THEN
    RAISE EXCEPTION 'A review note is required for rejected or suspended drivers';
  END IF;

  SELECT verification_status INTO v_old_status
  FROM public.driver_profiles WHERE user_id = p_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;

  IF p_status = 'approved' THEN
    FOREACH v_doc_type IN ARRAY ARRAY['license','rc','pollution','insurance','live_photo'] LOOP
      SELECT d.review_status INTO v_doc_status
      FROM public.driver_documents d
      WHERE d.driver_id = p_driver_id AND d.document_type = v_doc_type
      ORDER BY d.created_at DESC, d.id DESC LIMIT 1;
      IF v_doc_status IS DISTINCT FROM 'approved' THEN
        v_missing := array_append(v_missing, v_doc_type);
      END IF;
    END LOOP;
    IF NOT EXISTS (
      SELECT 1 FROM public.vehicles v
      WHERE v.driver_id = p_driver_id AND v.verification_status = 'approved'
    ) THEN
      v_missing := array_append(v_missing, 'approved_vehicle');
    END IF;
    IF cardinality(v_missing) > 0 THEN
      RAISE EXCEPTION 'Driver cannot be approved. Missing requirements: %', array_to_string(v_missing, ', ');
    END IF;
  END IF;

  UPDATE public.driver_profiles
  SET verification_status = p_status, online = false,
      review_note = CASE WHEN p_status IN ('rejected','suspended') THEN v_note ELSE NULL END
  WHERE user_id = p_driver_id;
  UPDATE public.vehicles
  SET active = (p_status = 'approved' AND verification_status = 'approved')
  WHERE driver_id = p_driver_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,'review_note',v_note,
      'approval_requires_latest_documents',ARRAY['license','rc','pollution','insurance','live_photo'],
      'approval_requires_approved_vehicle',true,
      'service_area_selection_required_for_driver_approval',false));

  v_title := CASE p_status
    WHEN 'approved' THEN 'Driver application approved | आवेदन स्वीकृत'
    WHEN 'rejected' THEN 'Driver application rejected | आवेदन अस्वीकृत'
    ELSE 'Driver account suspended | खाता निलंबित' END;
  v_body := CASE p_status
    WHEN 'approved' THEN 'Your driver application is approved. You can go online when an approved active vehicle is available. | आपका ड्राइवर आवेदन स्वीकृत है।'
    WHEN 'rejected' THEN 'Your driver application was rejected. Reason: ' || v_note || ' | कारण: ' || v_note
    ELSE 'Your driver account has been suspended. Reason: ' || v_note || ' | आपका ड्राइवर खाता निलंबित है।' END;
  INSERT INTO public.notifications(user_id,title,body) VALUES(p_driver_id,v_title,v_body);
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_status(
  p_hotel_id uuid, p_status text, p_review_note text DEFAULT NULL
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE
  v_old_status text;
  v_owner_id uuid;
  v_note text := NULLIF(btrim(coalesce(p_review_note, '')), '');
  v_body text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_hotel_id IS NULL OR p_status IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid hotel or status';
  END IF;
  IF p_status IN ('rejected','suspended') AND v_note IS NULL THEN
    RAISE EXCEPTION 'A review note is required for rejected or suspended hotels';
  END IF;

  SELECT approval_status, owner_id INTO v_old_status, v_owner_id
  FROM public.hotels WHERE id = p_hotel_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Hotel not found'; END IF;

  IF p_status = 'approved' THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_documents d
      WHERE d.hotel_id = p_hotel_id AND d.owner_id = v_owner_id AND d.review_status = 'approved'
    ) THEN RAISE EXCEPTION 'Hotel approval requires at least one approved hotel document'; END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_images i
      WHERE i.hotel_id = p_hotel_id AND i.owner_id = v_owner_id AND i.approval_status = 'approved'
    ) THEN RAISE EXCEPTION 'Hotel approval requires at least one approved hotel photo'; END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_rooms r
      JOIN public.room_inventory ri ON ri.room_id = r.id
      WHERE r.hotel_id = p_hotel_id AND r.active = true
        AND ri.stay_date >= current_date AND ri.available_count > 0
    ) THEN RAISE EXCEPTION 'Hotel approval requires an active room with future available inventory'; END IF;
  END IF;

  UPDATE public.hotels SET approval_status = p_status WHERE id = p_hotel_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'hotel_status_updated','hotel',p_hotel_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,
      'review_note',v_note,'security_deposit_required',false));

  v_body := CASE
    WHEN p_status = 'rejected' THEN 'आपके होटल आवेदन को अस्वीकार किया गया। कारण: ' || v_note
    WHEN p_status = 'suspended' THEN 'आपके होटल की स्थिति निलंबित है। कारण: ' || v_note
    ELSE 'आपके होटल आवेदन की स्थिति: ' || p_status END;
  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id)
  VALUES(v_owner_id,'Hotel application status updated | होटल आवेदन अपडेट',v_body,'hotel',p_hotel_id);
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_driver_status(uuid,text,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_set_hotel_status(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid,text,text) TO authenticated;
