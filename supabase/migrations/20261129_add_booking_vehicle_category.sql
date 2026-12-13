-- Additive, backward-compatible field for customer taxi category selection.
-- Existing rows remain NULL; existing vehicle_id continues to represent an assigned vehicle record.
ALTER TABLE public.bookings
ADD COLUMN IF NOT EXISTS vehicle_category text;

COMMENT ON COLUMN public.bookings.vehicle_category IS
'Customer requested vehicle category (e.g. scooter, bike, car, auto); vehicle_id remains the assigned vehicle record.';
