-- Customer extension of the existing RPC. Staging only; do not deploy Production without approval.
CREATE OR REPLACE FUNCTION public.admin_send_partner_message(
  p_audience text, p_recipient_phone text, p_title text, p_body text
)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
DECLARE v_count integer := 0; v_phone text; v_targets uuid[];
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('partner_messaging') THEN
    RAISE EXCEPTION 'Partner messaging permission required';
  END IF;
  IF p_audience IS NULL OR p_audience NOT IN ('driver','hotel','all_drivers','all_hotels','customer','all_customers') THEN
    RAISE EXCEPTION 'Invalid message audience';
  END IF;
  IF length(btrim(coalesce(p_title,''))) NOT BETWEEN 1 AND 120
     OR length(btrim(coalesce(p_body,''))) NOT BETWEEN 1 AND 2000 THEN
    RAISE EXCEPTION 'Title (1-120) and message (1-2000) are required';
  END IF;
  -- Customer messages are Owner-only. Existing partner permissions remain unchanged.
  IF p_audience IN ('customer','all_customers') THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.admin_accounts aa
      WHERE aa.user_id=auth.uid() AND aa.active=true AND lower(aa.admin_level)='owner'
    ) THEN
      RAISE EXCEPTION 'Owner Admin permission required for Customer messages' USING ERRCODE='42501';
    END IF;
    IF p_audience='customer' THEN
      -- Exact Indian mobile matching: prevent suffix matches across countries and
      -- fail closed if formatting variants belong to multiple eligible accounts.
      v_phone:=regexp_replace(coalesce(p_recipient_phone,''),'[^0-9]','','g');
      IF v_phone ~ '^91[0-9]{10}$' THEN v_phone:=right(v_phone,10);
      ELSIF v_phone ~ '^0[0-9]{10}$' THEN v_phone:=right(v_phone,10);
      END IF;
      IF v_phone !~ '^[0-9]{10}$' THEN RAISE EXCEPTION 'Valid 10-digit Customer mobile number required'; END IF;
      SELECT array_agg(p.id) INTO v_targets
      FROM public.profiles p
      WHERE p.account_status='active'
        AND EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=p.id AND ur.role='customer')
        AND NOT EXISTS(SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=p.id)
        AND regexp_replace(coalesce(p.phone,''),'[^0-9]','','g') IN (v_phone,'91'||v_phone,'0'||v_phone);
      IF coalesce(cardinality(v_targets),0)=0 THEN RAISE EXCEPTION 'Matching active registered Customer not found'; END IF;
      IF cardinality(v_targets)<>1 THEN RAISE EXCEPTION 'Multiple matching Customer accounts; message not sent'; END IF;
      INSERT INTO public.notifications(user_id,title,body,entity_type,metadata)
      VALUES(v_targets[1],btrim(p_title),btrim(p_body),'admin_customer_message',
             jsonb_build_object('sender_id',auth.uid(),'audience',p_audience,'delivery','in_app'));
      v_count:=1;
    ELSE
      WITH inserted AS (
        INSERT INTO public.notifications(user_id,title,body,entity_type,metadata)
        SELECT p.id,btrim(p_title),btrim(p_body),'admin_customer_message',
               jsonb_build_object('sender_id',auth.uid(),'audience',p_audience,'delivery','in_app')
        FROM public.profiles p
        WHERE p.account_status='active'
          AND EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=p.id AND ur.role='customer')
          AND NOT EXISTS(SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=p.id)
        RETURNING id
      ) SELECT count(*) INTO v_count FROM inserted;
    END IF;
    -- Keep a non-content audit record; no phone numbers or message body in logs.
    INSERT INTO public.audit_logs(actor_id,action,target_type,metadata)
    VALUES(auth.uid(),'admin_customer_message_sent','customer_message',
      jsonb_build_object('audience',p_audience,'recipient_count',v_count,'delivery','in_app'));
    RETURN v_count;
  END IF;
  IF p_audience IN ('driver','hotel') THEN
    v_phone := regexp_replace(coalesce(p_recipient_phone,''), '[^0-9]', '', 'g');
    IF length(v_phone) < 10 THEN RAISE EXCEPTION 'Valid recipient mobile number required'; END IF;
    WITH target AS (
      SELECT p.id FROM public.profiles p
      WHERE regexp_replace(coalesce(p.phone,''), '[^0-9]', '', 'g') LIKE '%' || right(v_phone,10)
        AND ((p_audience='driver' AND EXISTS (SELECT 1 FROM public.driver_profiles d WHERE d.user_id=p.id))
          OR (p_audience='hotel' AND EXISTS (SELECT 1 FROM public.hotels h WHERE h.owner_id=p.id)))
    ), inserted AS (
      INSERT INTO public.notifications(user_id,title,body,entity_type,metadata)
      SELECT id,btrim(p_title),btrim(p_body),'admin_partner_message',
        jsonb_build_object('sender_id',auth.uid(),'audience',p_audience,'delivery','in_app')
      FROM target RETURNING id
    ) SELECT count(*) INTO v_count FROM inserted;
    IF v_count=0 THEN RAISE EXCEPTION 'Matching registered partner not found'; END IF;
  ELSE
    WITH chosen AS (
      SELECT DISTINCT d.user_id AS id FROM public.driver_profiles d JOIN public.profiles p ON p.id=d.user_id
      WHERE p_audience='all_drivers'
      UNION
      SELECT DISTINCT h.owner_id AS id FROM public.hotels h JOIN public.profiles p ON p.id=h.owner_id
      WHERE p_audience='all_hotels'
    ), inserted AS (
      INSERT INTO public.notifications(user_id,title,body,entity_type,metadata)
      SELECT id,btrim(p_title),btrim(p_body),'admin_partner_message',
        jsonb_build_object('sender_id',auth.uid(),'audience',p_audience,'delivery','in_app')
      FROM chosen RETURNING id
    ) SELECT count(*) INTO v_count FROM inserted;
  END IF;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_send_partner_message(text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_send_partner_message(text,text,text,text) TO authenticated;
