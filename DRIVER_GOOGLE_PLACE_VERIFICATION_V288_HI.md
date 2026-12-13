# v288 – Driver Pickup/Drop Google Place Verification

- Driver can type any village, town, landmark, or full address for both Pickup and Drop.
- Google Places suggestions appear for both fields after at least 3 characters.
- Driver selects the matching suggestion to verify the location.
- Publishing a Sharing Trip is blocked unless BOTH Pickup and Drop have Google Place ID and coordinates.
- Editing either field clears its old place ID/coordinates, so stale verification cannot be reused.
- No fixed village/locality list is required.
- Android package remains `com.devboomisafar.app`; versionCode is 288.

Note: Google suggestions/details depend on the existing Supabase `google-maps-proxy` Edge Function and its configured Google Maps API access. This source change does not prove live API/device behavior; build and live verification are still required.
