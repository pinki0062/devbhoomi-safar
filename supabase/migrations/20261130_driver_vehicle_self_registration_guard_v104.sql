-- Drivers may create only their own inactive, pending vehicle rows.
-- Admin review RPCs remain responsible for approval and activation.
DROP POLICY IF EXISTS "Drivers can register own vehicle" ON public.vehicles;
CREATE POLICY "Drivers can register own pending vehicle"
ON public.vehicles
FOR INSERT
TO authenticated
WITH CHECK (
  driver_id = (SELECT auth.uid())
  AND active = false
  AND verification_status = 'pending'
);
