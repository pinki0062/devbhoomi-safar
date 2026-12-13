# Customer Taxi Booking History & Cancellation — v59

- Customer Booking History now displays taxi pickup, drop, scheduled time, vehicle category, fare quote, booking status, and assigned driver.
- Customer can request cancellation only while a taxi booking is `pending` and no driver is assigned.
- Cancellation is enforced by `customer_cancel_taxi_booking` on the server, scoped to `auth.uid()` and protected by a row lock.
- Driver-assigned or later-stage rides cannot be directly cancelled by the customer; customer should contact Support.
- Cancellation creates a `booking_events` record and an `audit_logs` entry. Existing booking status notification trigger notifies the customer when status changes.
- Admin booking monitoring already reads bookings from the shared `bookings` table; no separate admin table was introduced.
- Validation completed: `node --check App.js`, `node --check src/services/backend.js`. End-to-end device/authenticated user tests remain pending.
