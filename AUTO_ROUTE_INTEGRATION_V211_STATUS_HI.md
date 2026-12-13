# Devbhoomi Safar v211 – Auto Route Backend Integration

## Is version mein kiye gaye verified changes
- Taxi booking ka direct `bookings` table insert hata kar `google-maps-proxy` Edge Function invoke se connect kiya.
- App se booking type ko backend ke supported values mein map kiya: `local` ya `outstation_personal`.
- Edge Function response mein booking ID, route distance aur duration ko app tak pass kiya.
- App ke booking confirmation mein route distance/duration dikhane ka support joda.
- Live Supabase function `create_taxi_booking_with_quote_server_multistop` ko update karke database par maximum 2 intermediate Stops enforce kiye.

## Live database verification
- Supabase project: `azxlgjqxhncamdykdzjn`
- Migration: `limit_taxi_route_stops_to_two`
- Verification query result: `enforces_max_two = true`, `old_eight_limit = false`.
- Edge Function `google-maps-proxy` deployed version 14 ACTIVE hai; uske code mein Google Routes aur ORS fallback hai.

## Abhi pending / is ZIP ko final APK na samjhein
- Ride screen par GPS auto-pickup aur editable location.
- Pickup/Drop autocomplete UI aur map display.
- Stops UI (maximum 2) aur live route polyline rendering.
- ORS secret ki live availability aur end-to-end booking invocation test.
- Android native map/location dependencies aur EAS APK build.

Note: Is version mein route booking backend connection add hua hai, lekin user-facing map/GPS/Stops UI abhi complete nahi hai. Isliye ise production-ready ya final APK na samjhein.
