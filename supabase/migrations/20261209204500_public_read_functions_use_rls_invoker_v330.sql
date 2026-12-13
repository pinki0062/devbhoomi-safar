BEGIN;
CREATE OR REPLACE FUNCTION public.get_active_advertisements()
RETURNS TABLE(id uuid,title text,message text,advertiser_type text,image_path text,start_at timestamptz,end_at timestamptz)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path TO 'public','pg_temp'
AS $function$
  SELECT a.id,a.title,a.message,a.advertiser_type,a.image_path,a.start_at,a.end_at
  FROM public.ads a
  WHERE a.active=true AND a.approval_status='approved'
    AND (a.start_at IS NULL OR a.start_at<=now())
    AND (a.end_at IS NULL OR a.end_at>now())
  ORDER BY a.created_at DESC
  LIMIT 20;
$function$;

CREATE OR REPLACE FUNCTION public.get_advertisement_media(p_ad_id uuid)
RETURNS SETOF public.advertisement_media
LANGUAGE plpgsql SECURITY INVOKER
SET search_path TO 'public','pg_temp'
AS $function$
BEGIN
  IF NOT public.is_active_devboomi_admin()
     AND NOT EXISTS(
       SELECT 1 FROM public.ads a
       WHERE a.id=p_ad_id AND a.active=true AND a.approval_status='approved'
         AND a.start_at<=now() AND a.end_at>=now()
     ) THEN
    RAISE EXCEPTION 'Advertisement media unavailable';
  END IF;
  RETURN QUERY SELECT m.* FROM public.advertisement_media m
    WHERE m.ad_id=p_ad_id ORDER BY m.sort_order,m.created_at;
END;
$function$;

GRANT SELECT(service_key,enabled,customer_message) ON public.platform_service_settings TO anon,authenticated;
DROP POLICY IF EXISTS platform_service_settings_public_read ON public.platform_service_settings;
CREATE POLICY platform_service_settings_public_read ON public.platform_service_settings
  FOR SELECT TO anon,authenticated USING (true);

CREATE OR REPLACE FUNCTION public.get_platform_service_settings()
RETURNS TABLE(service_key text,enabled boolean,customer_message text)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path TO 'public','pg_temp'
AS $function$
  SELECT s.service_key,s.enabled,s.customer_message
  FROM public.platform_service_settings s
  ORDER BY s.service_key;
$function$;
COMMIT;
