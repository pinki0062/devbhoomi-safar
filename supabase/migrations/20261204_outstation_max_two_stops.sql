-- Limit Outstation Personal bookings to at most two intermediate stops.
ALTER TABLE public.bookings
  DROP CONSTRAINT IF EXISTS bookings_route_stops_is_array;
ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_route_stops_is_array
  CHECK (jsonb_typeof(route_stops) = 'array' AND jsonb_array_length(route_stops) <= 2);
