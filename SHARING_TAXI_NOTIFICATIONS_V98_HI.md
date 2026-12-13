# Sharing Taxi Notifications — v98

## Supabase
- SECURITY DEFINER trigger function with fixed search_path.
- Seat booking notifies both the driver and customer.
- Passenger cancellation notifies the driver while the trip remains scheduled.
- Trip started/completed/cancelled notifies confirmed passengers.
- Three AFTER triggers are installed on shared_taxi_bookings and shared_taxi_trips.
- Trigger function cannot be executed directly by PUBLIC, anon or authenticated.

## Expo
Existing Customer/Driver Notifications screens and Realtime subscription already consume public.notifications; no extra screen change was needed.

## Safety audit
- Seat booking atomically decrements available_seats only when enough seats remain, trip is scheduled and departure is at least two hours away.
- Customer cancellation checks ownership, locks booking/trip, restores seats up to total_seats and writes audit log.
- Trip publication requires approved online driver and active approved vehicle; requested seats cannot exceed vehicle capacity.
- Driver trip status transitions are guarded and audited.
- No test records were fabricated. Mobile end-to-end testing remains pending.
