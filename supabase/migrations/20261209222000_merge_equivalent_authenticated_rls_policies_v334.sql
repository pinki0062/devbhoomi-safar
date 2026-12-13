DO $$
DECLARE g record; r record; v_using text; v_check text; v_name text;
BEGIN
 FOR g IN
  SELECT tablename,cmd,roles FROM pg_policies
  WHERE schemaname='public' AND permissive='PERMISSIVE'
  GROUP BY tablename,cmd,roles
  HAVING count(*) > 1 AND roles = ARRAY['authenticated']::name[]
 LOOP
  SELECT string_agg('('||qual||')',' OR ' ORDER BY policyname) INTO v_using
  FROM pg_policies WHERE schemaname='public' AND tablename=g.tablename AND cmd=g.cmd AND roles=g.roles AND permissive='PERMISSIVE' AND qual IS NOT NULL;
  SELECT string_agg('('||with_check||')',' OR ' ORDER BY policyname) INTO v_check
  FROM pg_policies WHERE schemaname='public' AND tablename=g.tablename AND cmd=g.cmd AND roles=g.roles AND permissive='PERMISSIVE' AND with_check IS NOT NULL;
  FOR r IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename=g.tablename AND cmd=g.cmd AND roles=g.roles AND permissive='PERMISSIVE'
  LOOP EXECUTE format('DROP POLICY %I ON public.%I',r.policyname,g.tablename); END LOOP;
  v_name := left('merged_'||g.tablename||'_'||lower(g.cmd)||'_authenticated',63);
  EXECUTE format('CREATE POLICY %I ON public.%I AS PERMISSIVE FOR %s TO authenticated%s%s',
    v_name,g.tablename,g.cmd,
    CASE WHEN v_using IS NULL THEN '' ELSE ' USING ('||v_using||')' END,
    CASE WHEN v_check IS NULL THEN '' ELSE ' WITH CHECK ('||v_check||')' END);
 END LOOP;
END $$;
