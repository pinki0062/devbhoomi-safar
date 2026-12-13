-- v146 source-of-truth alignment for the already-deployed live RPC.
-- Safe to reapply: CREATE OR REPLACE preserves the function signature.
-- Live grant audit: authenticated EXECUTE=true; anon/public EXECUTE=false.
CREATE OR REPLACE FUNCTION public.owner_update_room_inventory(
    p_room_id uuid,
    p_stay_date date,
    p_new_available_count integer,
    p_price_override numeric DEFAULT NULL::numeric
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
    v_total_inventory integer;
    v_owner_id uuid;
    v_inventory_id uuid;
    v_reserved_count integer := 0;
    v_max_available integer := 0;
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Login required';
    END IF;

    IF p_room_id IS NULL OR p_stay_date IS NULL THEN
        RAISE EXCEPTION 'Room and stay date are required';
    END IF;

    IF p_new_available_count IS NULL OR p_new_available_count < 0 THEN
        RAISE EXCEPTION 'Available rooms cannot be negative';
    END IF;

    IF p_price_override IS NOT NULL AND p_price_override < 0 THEN
        RAISE EXCEPTION 'Price cannot be negative';
    END IF;

    SELECT r.total_inventory, h.owner_id
      INTO v_total_inventory, v_owner_id
      FROM public.hotel_rooms r
      JOIN public.hotels h ON h.id = r.hotel_id
     WHERE r.id = p_room_id
     FOR SHARE OF r, h;

    IF NOT FOUND OR v_owner_id IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION 'You do not own this hotel room';
    END IF;

    -- Serialize owner changes against customer booking creation for this room/date.
    SELECT ri.id
      INTO v_inventory_id
      FROM public.room_inventory ri
     WHERE ri.room_id = p_room_id
       AND ri.stay_date = p_stay_date
     FOR UPDATE;

    IF v_inventory_id IS NULL THEN
        RAISE EXCEPTION 'Inventory row not found for this room and date';
    END IF;

    -- Pending holds count only while still valid; confirmed bookings always reserve rooms.
    SELECT COALESCE(SUM(bi.quantity), 0)::integer
      INTO v_reserved_count
      FROM public.hotel_booking_items bi
      JOIN public.hotel_booking_groups bg ON bg.id = bi.group_id
     WHERE bi.room_id = p_room_id
       AND p_stay_date >= bg.check_in
       AND p_stay_date < bg.check_out
       AND (
            bg.booking_status = 'confirmed'
            OR (
                bg.booking_status = 'pending'
                AND bg.payment_status = 'pending'
                AND bg.hold_expires_at IS NOT NULL
                AND bg.hold_expires_at > now()
            )
       );

    v_max_available := GREATEST(v_total_inventory - v_reserved_count, 0);

    IF p_new_available_count > v_max_available THEN
        RAISE EXCEPTION
            'Requested availability (%) exceeds unreserved room capacity (%)',
            p_new_available_count, v_max_available;
    END IF;

    UPDATE public.room_inventory
       SET available_count = p_new_available_count,
           price_override = p_price_override
     WHERE id = v_inventory_id;

    RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.owner_update_room_inventory(uuid, date, integer, numeric) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.owner_update_room_inventory(uuid, date, integer, numeric) FROM anon;
GRANT EXECUTE ON FUNCTION public.owner_update_room_inventory(uuid, date, integer, numeric) TO authenticated;
