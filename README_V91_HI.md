# Devbhoomi Safar — v91

Taxi Ride Lifecycle audit update. The existing driver status RPC continues to lock the booking row, verify that the signed-in driver owns the booking, and enforce only these transitions: `accepted → driver_arriving → ongoing → completed`.

Each successful transition now also writes an `audit_logs` entry with the booking, customer, previous status, and new status. The existing `booking_events` history and `trg_notify_taxi_booking_status_change` notification trigger remain in place. No notification provider or paid service was added.

Migration: `supabase/migrations/20261130200000_taxi_ride_lifecycle_audit_v91.sql`.

No live ride records were created for testing. End-to-end testing still requires a real approved driver, approved vehicle, assigned service area, and a valid configured fare/terrain.
