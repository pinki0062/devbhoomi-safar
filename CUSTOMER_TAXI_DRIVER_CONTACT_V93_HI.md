# Customer Taxi Driver Details — v93

- Customer can request driver and assigned vehicle details only for their own active taxi booking.
- Supabase RPC verifies `auth.uid()` matches `bookings.customer_id`, the ride has a driver, and status is accepted/driver_arriving/ongoing.
- Driver name, phone, vehicle category/model and registration are returned by a restricted SECURITY DEFINER function.
- No public/anonymous execute permission is granted.
- Customer UI displays details and a call action in Taxi Booking History.
- Notification refresh also synchronizes the unread badge count.
