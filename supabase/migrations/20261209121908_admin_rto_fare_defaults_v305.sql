-- v305: Initial Admin-managed Uttarakhand RTO per-km fare defaults.
-- Admin can edit these using the existing Fare Management screen.
-- Category keys distinguish AC / Non-AC where the published list provides both.
DO $$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM (VALUES
  ('plain','sadharan_non_ac',16::numeric),('hilly','sadharan_non_ac',18::numeric),
  ('plain','sadharan_ac',18::numeric),('hilly','sadharan_ac',20::numeric),
  ('plain','deluxe_non_ac',20::numeric),('hilly','deluxe_non_ac',22::numeric),
  ('plain','deluxe_ac',22::numeric),('hilly','deluxe_ac',25::numeric),
  ('plain','luxury_non_ac',25::numeric),('hilly','luxury_non_ac',27::numeric),
  ('plain','super_luxury_non_ac',35::numeric),('hilly','super_luxury_non_ac',40::numeric)
 ) AS v(area_type,vehicle_category,per_km)
 LOOP
  IF EXISTS (SELECT 1 FROM public.fare_rules f WHERE f.area_type=r.area_type AND lower(trim(f.vehicle_category))=r.vehicle_category) THEN
   UPDATE public.fare_rules SET base_fare=0,minimum_fare=0,per_km=r.per_km,waiting_rate=0,night_rate=0,active_from=now(),active=true
    WHERE area_type=r.area_type AND lower(trim(vehicle_category))=r.vehicle_category;
  ELSE
   INSERT INTO public.fare_rules(area_type,vehicle_category,base_fare,minimum_fare,per_km,waiting_rate,night_rate,active_from,active)
    VALUES(r.area_type,r.vehicle_category,0,0,r.per_km,0,0,now(),true);
  END IF;
 END LOOP;
END $$;

-- Fare management RPC remains the write gate; only authorized Admin users can edit.
