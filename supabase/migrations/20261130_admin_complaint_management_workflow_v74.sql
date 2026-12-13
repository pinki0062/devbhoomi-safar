CREATE OR REPLACE FUNCTION public.admin_list_complaints()
RETURNS SETOF public.complaints
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('complaints') THEN
    RAISE EXCEPTION 'Complaints permission required';
  END IF;
  RETURN QUERY
    SELECT c.* FROM public.complaints c
    ORDER BY c.created_at DESC
    LIMIT 300;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_complaint_status(
  p_complaint_id uuid,
  p_status text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_old_status text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('complaints') THEN
    RAISE EXCEPTION 'Complaints permission required';
  END IF;
  IF p_status NOT IN ('pending','in_progress','resolved','rejected','closed') THEN
    RAISE EXCEPTION 'Invalid complaint status';
  END IF;
  SELECT status INTO v_old_status FROM public.complaints
   WHERE id = p_complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Complaint not found'; END IF;
  UPDATE public.complaints
     SET status = p_status,
         assigned_to = CASE WHEN p_status = 'in_progress' THEN auth.uid() ELSE assigned_to END
   WHERE id = p_complaint_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'complaint_status_updated','complaint',p_complaint_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status));
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_complaints() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_update_complaint_status(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_list_complaints() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_update_complaint_status(uuid,text) TO authenticated;
