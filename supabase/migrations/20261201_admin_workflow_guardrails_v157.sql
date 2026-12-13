-- v157: Tour Operator approval prerequisites, Parcel state machine, complaint status normalization.
CREATE OR REPLACE FUNCTION public.admin_set_tour_operator_status(
  p_operator_profile_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL
) RETURNS public.tour_operator_profiles
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_row public.tour_operator_profiles; v_missing text[];
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('tour_operator_verification') THEN RAISE EXCEPTION 'Tour operator verification permission required'; END IF;
  IF p_status NOT IN ('approved','rejected','suspended','pending') THEN RAISE EXCEPTION 'Invalid operator status'; END IF;
  SELECT * INTO v_row FROM public.tour_operator_profiles WHERE id=p_operator_profile_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Tour operator profile not found'; END IF;
  IF p_status='approved' THEN
    SELECT array_agg(req.doc_type) INTO v_missing
    FROM (VALUES ('pan'),('proprietorship_proof'),('business_address_proof'),('identity_proof')) req(doc_type)
    WHERE NOT EXISTS (SELECT 1 FROM public.tour_operator_documents d WHERE d.operator_profile_id=v_row.id AND d.document_type=req.doc_type AND d.review_status='approved');
    IF coalesce(array_length(v_missing,1),0)>0 THEN RAISE EXCEPTION 'Approval blocked. Required documents not approved: %', array_to_string(v_missing, ', '); END IF;
    IF nullif(btrim(v_row.tourism_certificate_number),'') IS NOT NULL THEN
      IF NOT EXISTS (SELECT 1 FROM public.tour_operator_documents d WHERE d.operator_profile_id=v_row.id AND d.document_type='tourism_certificate' AND d.review_status='approved') THEN RAISE EXCEPTION 'Tourism Certificate is entered but no approved certificate document exists'; END IF;
      IF v_row.tourism_certificate_expiry_date IS NULL OR v_row.tourism_certificate_expiry_date < CURRENT_DATE THEN RAISE EXCEPTION 'Tourism Certificate expiry date is missing or expired'; END IF;
      IF v_row.tourism_certificate_issue_date IS NOT NULL AND v_row.tourism_certificate_issue_date > CURRENT_DATE THEN RAISE EXCEPTION 'Tourism Certificate issue date cannot be in the future'; END IF;
      IF v_row.tourism_certificate_expiry_date <= coalesce(v_row.tourism_certificate_issue_date, CURRENT_DATE - 1) THEN RAISE EXCEPTION 'Tourism Certificate expiry date must be after issue date'; END IF;
    END IF;
  END IF;
  UPDATE public.tour_operator_profiles SET verification_status=p_status,review_note=nullif(left(coalesce(p_review_note,''),1000),''),reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now() WHERE id=p_operator_profile_id RETURNING * INTO v_row;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_set_tour_operator_status','tour_operator_profile',v_row.id,jsonb_build_object('verification_status',v_row.verification_status,'review_note',v_row.review_note));
  RETURN v_row;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_update_parcel_booking(p_booking_id uuid,p_status text,p_quoted_price numeric)
RETURNS public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
DECLARE v_row public.parcel_bookings; v_allowed boolean:=false;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN RAISE EXCEPTION 'Permission denied: booking_management'; END IF;
  IF p_status NOT IN ('pending','quoted','accepted','picked_up','in_transit','delivered','cancelled') THEN RAISE EXCEPTION 'Invalid parcel status'; END IF;
  IF p_quoted_price IS NOT NULL AND p_quoted_price<=0 THEN RAISE EXCEPTION 'Quoted price must be greater than zero'; END IF;
  SELECT * INTO v_row FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  v_allowed:=CASE v_row.status WHEN 'pending' THEN p_status IN ('quoted','cancelled') WHEN 'quoted' THEN p_status IN ('accepted','cancelled') WHEN 'accepted' THEN p_status IN ('picked_up','cancelled') WHEN 'picked_up' THEN p_status='in_transit' WHEN 'in_transit' THEN p_status='delivered' ELSE false END;
  IF p_status=v_row.status THEN v_allowed:=true; END IF;
  IF NOT v_allowed THEN RAISE EXCEPTION 'Invalid parcel transition: % -> %',v_row.status,p_status; END IF;
  IF p_status='quoted' AND (p_quoted_price IS NULL OR p_quoted_price<=0) THEN RAISE EXCEPTION 'A positive quoted price is required before setting status to quoted'; END IF;
  IF p_status='accepted' AND coalesce(p_quoted_price,v_row.quoted_price) IS NULL THEN RAISE EXCEPTION 'Parcel must have a quote before it can be accepted'; END IF;
  UPDATE public.parcel_bookings SET status=p_status,quoted_price=CASE WHEN p_quoted_price IS NOT NULL THEN p_quoted_price ELSE quoted_price END WHERE id=p_booking_id RETURNING * INTO v_row;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_update_parcel_booking','parcel_booking',v_row.id,jsonb_build_object('status',v_row.status,'quoted_price',v_row.quoted_price));
  RETURN v_row;
END; $$;

ALTER TABLE public.complaints ALTER COLUMN status SET DEFAULT 'pending';
UPDATE public.complaints SET status='pending' WHERE status='open';

CREATE OR REPLACE FUNCTION public.admin_update_complaint_status(p_complaint_id uuid,p_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
DECLARE v_old_status text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('complaints') THEN RAISE EXCEPTION 'Complaints permission required'; END IF;
  IF p_status NOT IN ('pending','in_progress','resolved','rejected','closed') THEN RAISE EXCEPTION 'Invalid complaint status'; END IF;
  SELECT status INTO v_old_status FROM public.complaints WHERE id=p_complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Complaint not found'; END IF;
  UPDATE public.complaints SET status=p_status,assigned_to=CASE WHEN p_status='in_progress' THEN auth.uid() ELSE assigned_to END WHERE id=p_complaint_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'complaint_status_updated','complaint',p_complaint_id,jsonb_build_object('old_status',v_old_status,'new_status',p_status));
  RETURN true;
END; $$;

REVOKE ALL ON FUNCTION public.admin_set_tour_operator_status(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_tour_operator_status(uuid,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_update_parcel_booking(uuid,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_update_parcel_booking(uuid,text,numeric) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_update_complaint_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_update_complaint_status(uuid,text) TO authenticated;
