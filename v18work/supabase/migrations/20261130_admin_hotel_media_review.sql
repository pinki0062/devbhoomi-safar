-- Admin-only hotel photo/document review. Additive migration; does not alter existing policies.
-- Requires the existing admin_accounts(user_id, active) table used by the Admin panel.
CREATE OR REPLACE FUNCTION public.admin_list_pending_hotel_images()
RETURNS SETOF public.hotel_images
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admin_accounts a WHERE a.user_id = auth.uid() AND a.active = true) THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  RETURN QUERY SELECT * FROM public.hotel_images WHERE approval_status = 'pending' ORDER BY created_at ASC;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_image_status(p_image_id uuid, p_status text)
RETURNS public.hotel_images
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v_row public.hotel_images;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admin_accounts a WHERE a.user_id = auth.uid() AND a.active = true) THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF p_status NOT IN ('approved', 'rejected') THEN RAISE EXCEPTION 'Invalid status'; END IF;
  UPDATE public.hotel_images SET approval_status = p_status
  WHERE id = p_image_id RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'Photo not found'; END IF;
  RETURN v_row;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_list_pending_hotel_documents()
RETURNS SETOF public.hotel_documents
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admin_accounts a WHERE a.user_id = auth.uid() AND a.active = true) THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  RETURN QUERY SELECT * FROM public.hotel_documents WHERE review_status = 'pending' ORDER BY created_at ASC;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_document_status(p_document_id uuid, p_status text)
RETURNS public.hotel_documents
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v_row public.hotel_documents;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admin_accounts a WHERE a.user_id = auth.uid() AND a.active = true) THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF p_status NOT IN ('approved', 'rejected') THEN RAISE EXCEPTION 'Invalid status'; END IF;
  UPDATE public.hotel_documents SET review_status = p_status
  WHERE id = p_document_id RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'Document not found'; END IF;
  RETURN v_row;
END; $$;

REVOKE ALL ON FUNCTION public.admin_list_pending_hotel_images() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_hotel_image_status(uuid,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_list_pending_hotel_documents() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_hotel_document_status(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_list_pending_hotel_images() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_image_status(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_pending_hotel_documents() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_document_status(uuid,text) TO authenticated;
