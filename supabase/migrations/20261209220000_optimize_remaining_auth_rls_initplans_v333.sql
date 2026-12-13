DO $$
DECLARE r record; v_cmd text; v_roles text; v_using text; v_check text; v_mode text;
BEGIN
 FOR r IN
  SELECT p.schemaname,p.tablename,p.policyname,p.roles,p.cmd,p.qual,p.with_check,p.permissive
  FROM pg_policies p
  WHERE p.schemaname='public'
    AND p.tablename IN ('hotel_booking_call_signals','hotel_booking_calls','hotel_booking_chat_messages','hotel_booking_chat_threads','subscription_payment_reviews')
    AND (coalesce(p.qual,'') || ' ' || coalesce(p.with_check,'')) LIKE '%auth.uid()%'
 LOOP
  v_cmd := CASE r.cmd WHEN 'SELECT' THEN 'SELECT' WHEN 'INSERT' THEN 'INSERT' WHEN 'UPDATE' THEN 'UPDATE' WHEN 'DELETE' THEN 'DELETE' ELSE 'ALL' END;
  SELECT string_agg(quote_ident(x), ', ') INTO v_roles FROM unnest(r.roles) x;
  v_using := CASE WHEN r.qual IS NULL THEN '' ELSE ' USING (' || replace(r.qual,'auth.uid()','(select auth.uid())') || ')' END;
  v_check := CASE WHEN r.with_check IS NULL THEN '' ELSE ' WITH CHECK (' || replace(r.with_check,'auth.uid()','(select auth.uid())') || ')' END;
  v_mode := CASE WHEN r.permissive='PERMISSIVE' THEN 'PERMISSIVE' ELSE 'RESTRICTIVE' END;
  EXECUTE format('DROP POLICY %I ON %I.%I',r.policyname,r.schemaname,r.tablename);
  EXECUTE format('CREATE POLICY %I ON %I.%I AS %s FOR %s TO %s%s%s',
    r.policyname,r.schemaname,r.tablename,v_mode,v_cmd,v_roles,v_using,v_check);
 END LOOP;
END $$;
