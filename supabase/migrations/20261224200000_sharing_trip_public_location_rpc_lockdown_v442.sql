-- Public live-location reads are performed only by the Edge Function using service-role access.
-- Remove the earlier SECURITY DEFINER RPC so anonymous clients cannot invoke it directly.
drop function if exists public.public_get_shared_trip_live_location(text);
