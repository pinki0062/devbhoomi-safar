-- v421: The platform service gate is a trigger-only function.
-- Do not expose direct RPC execution to anonymous or authenticated clients.
REVOKE ALL ON FUNCTION public.enforce_platform_service_enabled_on_booking() FROM PUBLIC, anon, authenticated;