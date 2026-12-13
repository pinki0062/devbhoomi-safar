-- Ensure no concurrent write can create multiple active rules for one area/vehicle.
CREATE UNIQUE INDEX IF NOT EXISTS fare_rules_one_active_per_area_vehicle
ON public.fare_rules(area_type,vehicle_category)
WHERE active = true;
