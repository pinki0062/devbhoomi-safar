-- Devbhoomi Safar v81: add missing indexes to public-schema foreign-key columns.
-- Non-destructive performance improvement; no row data or access policies are changed.
DO $$
DECLARE
  f record;
  v_cols text;
  v_name text;
BEGIN
  FOR f IN
    SELECT c.conname, c.conrelid, c.conrelid::regclass AS table_ref,
           n.nspname AS schema_name, t.relname AS table_name, c.conkey
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE c.contype = 'f' AND n.nspname = 'public'
      AND NOT EXISTS (
        SELECT 1 FROM pg_index i
        WHERE i.indrelid = c.conrelid AND i.indisvalid AND i.indisready
          AND (SELECT array_agg(k.attnum ORDER BY k.ord)
               FROM unnest(i.indkey) WITH ORDINALITY k(attnum, ord)
               WHERE k.ord <= cardinality(c.conkey)) = c.conkey
      )
  LOOP
    SELECT string_agg(format('%I', a.attname), ', ' ORDER BY u.ord)
      INTO v_cols
    FROM unnest(f.conkey) WITH ORDINALITY u(attnum, ord)
    JOIN pg_attribute a ON a.attrelid = f.conrelid AND a.attnum = u.attnum;
    v_name := left('idx_fk_' || f.table_name || '_' || replace(v_cols, ', ', '_'), 46)
              || '_' || substr(md5(f.conname), 1, 8);
    EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON %I.%I (%s)',
                   v_name, f.schema_name, f.table_name, v_cols);
  END LOOP;
END
$$;
