-- Staging only, coordinate with the new APK: v377 uses wildcard hotel selects.
-- Preserve hotel registration INSERT, existing RLS, and the permission-checked
-- admin_list_hotel_management / owner-only update_my_hotel_location RPCs.
REVOKE SELECT ON public.hotels FROM PUBLIC, anon, authenticated;
REVOKE SELECT (owner_phone) ON public.hotels FROM PUBLIC, anon, authenticated;
GRANT SELECT (id,owner_id,name,address,description,amenities,approval_status,created_at,latitude,longitude,place_id,category,owner_name,registration_number,facilities)
  ON public.hotels TO anon, authenticated;
