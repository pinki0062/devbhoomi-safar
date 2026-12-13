CREATE OR REPLACE FUNCTION public.seed_room_inventory_for_new_room()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NEW.total_inventory IS NULL OR NEW.total_inventory < 1 THEN
    RAISE EXCEPTION 'Room inventory must be at least one';
  END IF;

  INSERT INTO public.room_inventory (room_id, stay_date, available_count)
  SELECT NEW.id, CURRENT_DATE + day_offset, NEW.total_inventory
  FROM generate_series(0, 729) AS day_offset
  ON CONFLICT (room_id, stay_date) DO NOTHING;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_seed_room_inventory_for_new_room ON public.hotel_rooms;
CREATE TRIGGER trg_seed_room_inventory_for_new_room
AFTER INSERT ON public.hotel_rooms
FOR EACH ROW
EXECUTE FUNCTION public.seed_room_inventory_for_new_room();
