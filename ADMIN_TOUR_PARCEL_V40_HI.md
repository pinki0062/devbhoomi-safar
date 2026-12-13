# Devbhoomi Safar v40 – Admin Tour Package और Parcel Management

## इस संस्करण में
- Admin menu में Tour Packages और Parcel Bookings जोड़े गए।
- Tour package Admin create/edit कर सकता है: title, description, adult/child rate, duration, itinerary, inclusions और exclusions.
- नया/edited package Pending और inactive रहता है; Admin approval के बाद ही customer listing में दिखाई देगा।
- Admin package approve/publish, pause और reject कर सकता है।
- Parcel booking list में pickup/drop, विवरण, customer और quoted price दिखते हैं।
- Admin parcel quote और status बदल सकता है: pending, quoted, accepted, picked_up, in_transit, delivered, cancelled.
- सभी Admin writes SECURITY DEFINER RPC के भीतर `private.admin_has_permission('booking_management')` से जाँचे जाते हैं और audit log लिखते हैं।
- RPC execution anon/PUBLIC से revoke, authenticated को grant; वास्तविक permission function में जाँची जाती है।

## Database
Migration: `admin_tour_package_and_parcel_workflows_v40`
- `admin_list_tour_packages()`
- `admin_save_tour_package(...)`
- `admin_set_tour_package_status(...)`
- `admin_list_parcel_bookings()`
- `admin_update_parcel_booking(...)`

## सीमाएँ / आगे का काम
- Parcel customer-facing status/quote notifications और payment collection अभी नहीं जोड़े गए।
- Tour package booking payment gateway अभी deferred है।
- Google Places autocomplete सभी Taxi/Hotel/Parcel location inputs में अभी लागू नहीं है। Existing Maps route helper requires configured Google Maps API key; `.env.example` में key खाली है। Places/Geocoding/Directions key configuration और shared location picker अगला integration task है।
- Mobile/Android E2E testing अभी नहीं की गई; mobile testing user instruction के अनुसार अंतिम चरण में होगी।

## Checks
- `node --check App.js`
- `node --check src/services/backend.js`
- Supabase RPC ACL check: सभी पाँच नए RPC `anon_exec=false`, `authenticated_exec=true`।
