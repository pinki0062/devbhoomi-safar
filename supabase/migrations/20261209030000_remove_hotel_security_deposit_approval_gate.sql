-- Devbhoomi Safar v295: Security deposits are retired; hotel approval must not depend on them.
-- Preserve the existing document, photo, inventory, permission, notification and audit safeguards.
CREATE OR REPLACE FUNCTION public.admin_set_hotel_status(
  p_hotel_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO public, private, pg_temp
AS $function$
DECLARE
  v_old_status text;
  v_owner_id uuid;
  v_note text := nullif(trim(p_review_note), '');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required';
  END IF;
  IF p_hotel_id IS NULL OR p_status NOT IN ('approved', 'rejected', 'suspended') THEN
    RAISE EXCEPTION 'Invalid hotel or status';
  END IF;
  IF p_status = 'rejected' AND v_note IS NULL THEN
    RAISE EXCEPTION 'Hotel rejection reason is required';
  END IF;

  SELECT approval_status, owner_id
    INTO v_old_status, v_owner_id
    FROM public.hotels
   WHERE id = p_hotel_id
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Hotel not found'; END IF;

  IF p_status = 'approved' THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_documents d
       WHERE d.hotel_id = p_hotel_id AND d.owner_id = v_owner_id AND d.review_status = 'approved'
    ) THEN
      RAISE EXCEPTION 'Hotel approval requires at least one approved hotel document';
    END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_images i
       WHERE i.hotel_id = p_hotel_id AND i.owner_id = v_owner_id AND i.approval_status = 'approved'
    ) THEN
      RAISE EXCEPTION 'Hotel approval requires at least one approved hotel photo';
    END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.hotel_rooms r
      JOIN public.room_inventory ri ON ri.room_id = r.id
       WHERE r.hotel_id = p_hotel_id AND r.active = true
         AND ri.stay_date >= current_date AND ri.available_count > 0
    ) THEN
      RAISE EXCEPTION 'Hotel approval requires an active room with future available inventory';
    END IF;
  END IF;

  UPDATE public.hotels SET approval_status = p_status WHERE id = p_hotel_id;
  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (
    auth.uid(), 'hotel_status_updated', 'hotel', p_hotel_id,
    jsonb_build_object(
      'old_status', v_old_status,
      'new_status', p_status,
      'review_note', CASE WHEN p_status = 'rejected' THEN v_note ELSE NULL END,
      'security_deposit_required', false
    )
  );
  INSERT INTO public.notifications(user_id, title, body, entity_type, entity_id)
  VALUES (
    v_owner_id,
    'Hotel application status updated | होटल आवेदन अपडेट',
    CASE WHEN p_status = 'rejected'
      THEN 'आपके होटल आवेदन को अस्वीकार किया गया। कारण: ' || v_note
      ELSE 'आपके होटल आवेदन की स्थिति: ' || p_status
    END,
    'hotel', p_hotel_id
  );
  RETURN true;
END;
$function$;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid, text, text) TO authenticated;
