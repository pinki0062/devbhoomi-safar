-- Advertisement media expansion. Keeps the existing private bucket and approval workflow.
-- Apply this migration to the linked Supabase project before testing uploads.

UPDATE storage.buckets
SET allowed_mime_types = ARRAY[
  'image/jpeg','image/png','image/webp','image/heic','image/heif','image/bmp','image/gif',
  'video/mp4','video/quicktime','video/webm','video/3gpp',
  'application/pdf','application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document','text/plain',
  'audio/mpeg','audio/mp4','audio/wav'
],
file_size_limit = 52428800
WHERE id = 'advertisement-images';

CREATE TABLE IF NOT EXISTS public.advertisement_media (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ad_id uuid NOT NULL REFERENCES public.ads(id) ON DELETE CASCADE,
  storage_path text NOT NULL UNIQUE,
  media_type text NOT NULL CHECK (media_type IN ('image','video','document','audio')),
  mime_type text NOT NULL,
  file_name text NOT NULL,
  size_bytes bigint NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 52428800),
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.advertisement_media ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS advertisement_media_admin_read ON public.advertisement_media;
CREATE POLICY advertisement_media_admin_read ON public.advertisement_media
FOR SELECT TO authenticated USING (public.is_active_devbhoomi_admin());

DROP POLICY IF EXISTS advertisement_media_public_approved_read ON public.advertisement_media;
CREATE POLICY advertisement_media_public_approved_read ON public.advertisement_media
FOR SELECT TO anon, authenticated USING (
  EXISTS (
    SELECT 1 FROM public.ads a
    WHERE a.id = advertisement_media.ad_id
      AND a.active = true AND a.approval_status = 'approved'
      AND a.start_at <= now() AND a.end_at >= now()
  )
);

CREATE OR REPLACE FUNCTION public.admin_attach_advertisement_media(
  p_ad_id uuid, p_storage_path text, p_media_type text, p_mime_type text,
  p_file_name text, p_size_bytes bigint, p_sort_order integer DEFAULT 0
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
DECLARE v_id uuid;
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN RAISE EXCEPTION 'Admin permission required'; END IF;
  IF p_media_type NOT IN ('image','video','document','audio') THEN RAISE EXCEPTION 'Unsupported media type'; END IF;
  IF p_size_bytes <= 0 OR p_size_bytes > 52428800 THEN RAISE EXCEPTION 'Invalid media size'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.ads WHERE id = p_ad_id) THEN RAISE EXCEPTION 'Advertisement not found'; END IF;
  IF split_part(p_storage_path, '/', 1) <> auth.uid()::text THEN RAISE EXCEPTION 'Invalid storage owner path'; END IF;
  INSERT INTO public.advertisement_media(ad_id,storage_path,media_type,mime_type,file_name,size_bytes,sort_order)
  VALUES(p_ad_id,p_storage_path,p_media_type,p_mime_type,p_file_name,p_size_bytes,coalesce(p_sort_order,0))
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_advertisement_media(p_ad_id uuid)
RETURNS SETOF public.advertisement_media
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_active_devbhoomi_admin() AND NOT EXISTS (
    SELECT 1 FROM public.ads a WHERE a.id=p_ad_id AND a.active=true
      AND a.approval_status='approved' AND a.start_at<=now() AND a.end_at>=now()
  ) THEN RAISE EXCEPTION 'Advertisement media unavailable'; END IF;
  RETURN QUERY SELECT * FROM public.advertisement_media WHERE ad_id=p_ad_id ORDER BY sort_order,created_at;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_attach_advertisement_media(uuid,text,text,text,text,bigint,integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_advertisement_media(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_attach_advertisement_media(uuid,text,text,text,text,bigint,integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_advertisement_media(uuid) TO anon, authenticated;
