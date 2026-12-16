-- get_my_sharing_bookings finalizes due fares before returning booking rows.
-- PostgreSQL requires VOLATILE for a function that performs database writes.
ALTER FUNCTION public.get_my_sharing_bookings() VOLATILE;
