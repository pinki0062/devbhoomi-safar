-- Devbhoomi Safar v80: optimize RLS policies by evaluating auth.uid() once per statement.
-- This preserves every existing policy predicate and only wraps row-invariant auth.uid() calls.

DO $$
DECLARE
  p record;
  v_using text;
  v_check text;
  v_stmt text;
  v_changed integer := 0;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (
        (qual LIKE '%auth.uid()%' AND lower(qual) NOT LIKE '%select auth.uid%')
        OR
        (with_check LIKE '%auth.uid()%' AND lower(with_check) NOT LIKE '%select auth.uid%')
      )
  LOOP
    v_using := CASE WHEN p.qual IS NULL THEN NULL
      ELSE replace(p.qual, 'auth.uid()', '(select auth.uid())') END;
    v_check := CASE WHEN p.with_check IS NULL THEN NULL
      ELSE replace(p.with_check, 'auth.uid()', '(select auth.uid())') END;

    v_stmt := format('ALTER POLICY %I ON %I.%I',
      p.policyname, p.schemaname, p.tablename);

    IF v_using IS NOT NULL THEN
      v_stmt := v_stmt || format(' USING (%s)', v_using);
    END IF;
    IF v_check IS NOT NULL THEN
      v_stmt := v_stmt || format(' WITH CHECK (%s)', v_check);
    END IF;

    EXECUTE v_stmt;
    v_changed := v_changed + 1;
  END LOOP;
  RAISE NOTICE 'Optimized % RLS policies with query-cached auth.uid()', v_changed;
END
$$;
