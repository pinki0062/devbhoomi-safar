-- Real functional defects found during transactional booking test.
-- Keep legacy Car/Taxi plus the approved four-wheel commercial groups.
CREATE OR REPLACE FUNCTION public.guard_shared_taxi_vehicle_category()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE category_name text;
BEGIN
 SELECT lower(category) INTO category_name FROM public.vehicles WHERE id=NEW.vehicle_id;
 IF category_name IS NULL OR category_name NOT IN ('car','taxi','sedan','max_bolero','suv_muv','seven_seater','tempo_traveller') THEN
  RAISE EXCEPTION 'Sharing Taxi requires an approved eligible passenger vehicle';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_shared_taxi_vehicle_category() FROM PUBLIC,anon,authenticated;
-- Existing booking inventory locks and tax-inclusive rates remain unchanged.
DO $patch$
DECLARE d text; anchor text:='-- Release expired pending holds';
BEGIN
 SELECT pg_get_functiondef('public.create_hotel_booking(uuid,date,date,integer,text,jsonb)'::regprocedure) INTO d;
 IF position(anchor in d)=0 THEN RAISE EXCEPTION 'Hotel booking capacity anchor missing';END IF;
 d:=replace(d,anchor,$body$
 -- Validate room capacity on the server, not only the UI.
 IF EXISTS(SELECT 1 FROM jsonb_to_recordset(p_items) AS x(room_id uuid,quantity integer,guests integer)
 JOIN public.hotel_rooms hr ON hr.id=x.room_id
 WHERE hr.archived_at IS NOT NULL OR hr.max_adults IS NULL OR hr.max_children IS NULL
 OR hr.gst_included IS DISTINCT FROM true OR x.guests::bigint>x.quantity::bigint*(hr.max_adults+hr.max_children))
 THEN RAISE EXCEPTION 'Choose a room with completed capacity and GST-inclusive rate, and stay within its guest capacity'; END IF;
 -- Release expired pending holds$body$);
 EXECUTE d;
END $patch$;
