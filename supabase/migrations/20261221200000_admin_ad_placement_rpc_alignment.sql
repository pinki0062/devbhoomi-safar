-- Keep the Admin Advertisement form and database RPC contract aligned.
-- The current app supports poster, Devbhoomi ticker and partner ticker placements.
-- Source-only migration: do not apply to any live database without separate approval.

ALTER TABLE public.ads
  ADD COLUMN IF NOT EXISTS placement text NOT NULL DEFAULT 'poster';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.ads'::regclass
      AND conname = 'ads_placement_allowed_check'
  ) THEN
    ALTER TABLE public.ads
      ADD CONSTRAINT ads_placement_allowed_check
      CHECK (placement IN ('poster','devbhoomi_ticker','partner_ticker')) NOT VALID;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_save_ad(
  p_ad_id uuid,
  p_advertiser_type text,
  p_title text,
  p_image_path text,
  p_message text,
  p_start_at timestamptz,
  p_end_at timestamptz,
  p_placement text DEFAULT 'poster'
) RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE
  v_id uuid;
  v_placement text := lower(trim(coalesce(p_placement, 'poster')));
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required' USING ERRCODE = '42501';
  END IF;
  IF nullif(trim(coalesce(p_advertiser_type, '')), '') IS NULL
     OR nullif(trim(coalesce(p_title, '')), '') IS NULL THEN
    RAISE EXCEPTION 'Advertiser type and title are required';
  END IF;
  IF v_placement NOT IN ('poster','devbhoomi_ticker','partner_ticker') THEN
    RAISE EXCEPTION 'Invalid advertisement placement';
  END IF;
  IF p_start_at IS NOT NULL AND p_end_at IS NOT NULL AND p_end_at <= p_start_at THEN
    RAISE EXCEPTION 'Advertisement end must be after start';
  END IF;

  IF p_ad_id IS NULL THEN
    INSERT INTO public.ads(
      advertiser_type,title,image_path,message,start_at,end_at,placement,active,approval_status
    ) VALUES (
      trim(p_advertiser_type),trim(p_title),p_image_path,
      nullif(trim(coalesce(p_message,'')),''),p_start_at,p_end_at,v_placement,false,'pending'
    ) RETURNING id INTO v_id;
  ELSE
    UPDATE public.ads
       SET advertiser_type=trim(p_advertiser_type),
           title=trim(p_title),
           image_path=p_image_path,
           message=nullif(trim(coalesce(p_message,'')),''),
           start_at=p_start_at,
           end_at=p_end_at,
           placement=v_placement,
           active=false,
           approval_status='pending'
     WHERE id=p_ad_id
     RETURNING id INTO v_id;
    IF v_id IS NULL THEN
      RAISE EXCEPTION 'Advertisement not found';
    END IF;
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'ad_saved','advertisement',v_id,
    jsonb_build_object('approval_status','pending','placement',v_placement));
  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text) TO authenticated;
