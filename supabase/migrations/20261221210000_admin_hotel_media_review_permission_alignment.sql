-- Align Hotel media review RPC authorization with the Admin Operator permission catalog.
-- Photos use hotel_media_review; hotel documents use hotel_verification.
-- Source-only migration: do not apply to Production without separate approval.

CREATE OR REPLACE FUNCTION public.admin_list_pending_hotel_images()
RETURNS SETOF public.hotel_images
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_media_review') THEN
    RAISE EXCEPTION 'Hotel media review permission required' USING errcode='42501';
  END IF;
  RETURN QUERY
    SELECT hi.* FROM public.hotel_images hi
    WHERE hi.approval_status='pending'
    ORDER BY hi.created_at ASC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_image_status(
  p_image_id uuid, p_status text
) RETURNS public.hotel_images
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE v_row public.hotel_images;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_media_review') THEN
    RAISE EXCEPTION 'Hotel media review permission required' USING errcode='42501';
  END IF;
  IF p_image_id IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Invalid hotel image or review status';
  END IF;
  UPDATE public.hotel_images
     SET approval_status=p_status
   WHERE id=p_image_id AND approval_status='pending'
   RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Pending hotel image not found';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'hotel_image_'||p_status,'hotel_image',v_row.id,
    jsonb_build_object('hotel_id',v_row.hotel_id,'owner_id',v_row.owner_id));
  RETURN v_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_list_pending_hotel_documents()
RETURNS SETOF public.hotel_documents
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required' USING errcode='42501';
  END IF;
  RETURN QUERY
    SELECT hd.* FROM public.hotel_documents hd
    WHERE hd.review_status='pending'
    ORDER BY hd.created_at ASC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_document_status(
  p_document_id uuid, p_status text
) RETURNS public.hotel_documents
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE v_row public.hotel_documents;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required' USING errcode='42501';
  END IF;
  IF p_document_id IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Invalid hotel document or review status';
  END IF;
  UPDATE public.hotel_documents
     SET review_status=p_status
   WHERE id=p_document_id AND review_status='pending'
   RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Pending hotel document not found';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'hotel_document_'||p_status,'hotel_document',v_row.id,
    jsonb_build_object('hotel_id',v_row.hotel_id,'owner_id',v_row.owner_id));
  RETURN v_row;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_list_pending_hotel_images() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_set_hotel_image_status(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_list_pending_hotel_documents() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_set_hotel_document_status(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_pending_hotel_images() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_image_status(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_pending_hotel_documents() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_document_status(uuid,text) TO authenticated;
