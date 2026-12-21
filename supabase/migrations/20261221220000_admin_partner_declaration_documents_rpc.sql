-- Owner-only RPCs for versioned Partner Declaration / Rules documents.
-- Existing partner_declaration_documents rows are preserved; publishing a new
-- version only deactivates the previous active version for that partner type.

CREATE UNIQUE INDEX IF NOT EXISTS partner_declaration_documents_one_active_per_type_idx
  ON public.partner_declaration_documents (partner_type)
  WHERE active = true;

CREATE OR REPLACE FUNCTION public.owner_list_partner_declaration_documents()
RETURNS TABLE (
  partner_type text,
  version text,
  title_hi text,
  body_hi text,
  title_en text,
  body_en text,
  active boolean,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Active Owner permission required' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT d.partner_type, d.version, d.title_hi, d.body_hi,
         d.title_en, d.body_en, d.active, d.created_at
  FROM public.partner_declaration_documents d
  ORDER BY d.partner_type, d.created_at DESC, d.version DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.owner_save_partner_declaration_document(
  p_partner_type text,
  p_version text,
  p_title_hi text,
  p_body_hi text,
  p_title_en text,
  p_body_en text,
  p_active boolean DEFAULT false
)
RETURNS public.partner_declaration_documents
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE
  v_type text := lower(trim(coalesce(p_partner_type, '')));
  v_version text := trim(coalesce(p_version, ''));
  v_row public.partner_declaration_documents%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Active Owner permission required' USING ERRCODE = '42501';
  END IF;

  IF v_type NOT IN ('driver', 'hotel_owner', 'vehicle_owner') THEN
    RAISE EXCEPTION 'Invalid partner type' USING ERRCODE = '22023';
  END IF;
  IF v_version = '' OR length(v_version) > 160 THEN
    RAISE EXCEPTION 'Version ID is required and must be at most 160 characters' USING ERRCODE = '22023';
  END IF;
  IF nullif(trim(coalesce(p_title_hi, '')), '') IS NULL
     OR nullif(trim(coalesce(p_title_en, '')), '') IS NULL
     OR nullif(trim(coalesce(p_body_hi, '')), '') IS NULL
     OR nullif(trim(coalesce(p_body_en, '')), '') IS NULL
     OR length(p_body_hi) > 20000 OR length(p_body_en) > 20000
     OR length(p_title_hi) > 160 OR length(p_title_en) > 160 THEN
    RAISE EXCEPTION 'Hindi and English titles and complete rule text are required within the allowed length' USING ERRCODE = '22023';
  END IF;

  -- Serialize version publishing per partner type so two simultaneous Owner
  -- publishes cannot leave two active versions.
  PERFORM pg_advisory_xact_lock(hashtextextended('partner-declaration:' || v_type, 0));

  IF coalesce(p_active, false) THEN
    UPDATE public.partner_declaration_documents
       SET active = false
     WHERE partner_type = v_type AND active = true;
  END IF;

  INSERT INTO public.partner_declaration_documents (
    partner_type, version, title_hi, body_hi, title_en, body_en, active
  ) VALUES (
    v_type, v_version, trim(p_title_hi), p_body_hi, trim(p_title_en), p_body_en, coalesce(p_active, false)
  )
  RETURNING * INTO v_row;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (
    auth.uid(),
    CASE WHEN coalesce(p_active, false)
      THEN 'partner_declaration_version_published'
      ELSE 'partner_declaration_version_drafted' END,
    'partner_declaration_document',
    NULL,
    jsonb_build_object('partner_type', v_type, 'version', v_version, 'active', coalesce(p_active, false))
  );

  RETURN v_row;
END;
$function$;

REVOKE ALL ON FUNCTION public.owner_list_partner_declaration_documents() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.owner_save_partner_declaration_document(text, text, text, text, text, text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_list_partner_declaration_documents() TO authenticated;
GRANT EXECUTE ON FUNCTION public.owner_save_partner_declaration_document(text, text, text, text, text, text, boolean) TO authenticated;
