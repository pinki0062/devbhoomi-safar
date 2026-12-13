CREATE OR REPLACE FUNCTION public.admin_attach_advertisement_media(
 p_ad_id uuid,p_storage_path text,p_media_type text,p_mime_type text,p_file_name text,p_size_bytes bigint,p_sort_order integer DEFAULT 0
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
  RAISE EXCEPTION 'Advertisement permission required';
 END IF;
 IF p_media_type NOT IN ('image','video','document','audio') THEN RAISE EXCEPTION 'Unsupported media type'; END IF;
 IF p_size_bytes IS NULL OR p_size_bytes<=0 OR p_size_bytes>52428800 THEN RAISE EXCEPTION 'Invalid media size'; END IF;
 IF p_ad_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.ads WHERE id=p_ad_id) THEN RAISE EXCEPTION 'Advertisement not found'; END IF;
 IF nullif(trim(p_storage_path),'') IS NULL OR split_part(p_storage_path,'/',1)<>auth.uid()::text THEN RAISE EXCEPTION 'Invalid storage owner path'; END IF;
 INSERT INTO public.advertisement_media(ad_id,storage_path,media_type,mime_type,file_name,size_bytes,sort_order)
 VALUES(p_ad_id,p_storage_path,p_media_type,p_mime_type,p_file_name,p_size_bytes,coalesce(p_sort_order,0))
 RETURNING id INTO v_id;
 RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_delete_advertisement(p_ad_id uuid)
RETURNS text[]
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_paths text[];
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
  RAISE EXCEPTION 'Advertisement permission required';
 END IF;
 IF p_ad_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.ads WHERE id=p_ad_id) THEN
  RAISE EXCEPTION 'Advertisement not found';
 END IF;
 SELECT coalesce(array_agg(storage_path),ARRAY[]::text[]) INTO v_paths
 FROM public.advertisement_media WHERE ad_id=p_ad_id;
 DELETE FROM public.advertisement_media WHERE ad_id=p_ad_id;
 DELETE FROM public.ads WHERE id=p_ad_id;
 RETURN v_paths;
END;
$function$;
