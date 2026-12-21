-- v415: Align the staging unique active-driver index with v414.
-- A Driver remains reserved while Customer fare confirmation is pending.
DROP INDEX IF EXISTS public.taxi_local_dispatch_one_active_offer_per_driver_idx;
DROP INDEX IF EXISTS public.taxi_local_dispatch_one_active_driver_idx;
CREATE UNIQUE INDEX taxi_local_dispatch_one_active_driver_idx
  ON public.taxi_local_dispatch_sessions(current_driver_id)
  WHERE current_driver_id IS NOT NULL
    AND status IN ('offering','fare_confirmation');
