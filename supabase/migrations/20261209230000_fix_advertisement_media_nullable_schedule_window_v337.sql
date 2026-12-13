CREATE OR REPLACE FUNCTION public.get_advertisement_media(p_ad_id uuid)
RETURNS SETOF public.advertisement_media
LANGUAGE plpgsql
SET search_path TO 'public','pg_temp'
AS $function$
BEGIN
  IF p_ad_id IS NULL THEN
    RAISE EXCEPTION 'Advertisement ID is required';
  END IF;

  IF NOT public.is_active_devboomi_admin()
     AND NOT EXISTS (
       SELECT 1
       FROM public.ads a
       WHERE a.id=p_ad_id
         AND a.active=true
         AND a.approval_status='approved'
         AND (a.start_at IS NULL OR a.start_at<=now())
         AND (a.end_at IS NULL OR a.end_at>now())
     ) THEN
    RAISE EXCEPTION 'Advertisement media unavailable';
  END IF;

  RETURN QUERY
  SELECT m.*
  FROM public.advertisement_media m
  WHERE m.ad_id=p_ad_id
  ORDER BY m.sort_order,m.created_at;
END;
$function$;
