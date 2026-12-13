# Devbhoomi Safar v201

- ORS_API_KEY Supabase Secret configured by user.
- Supabase Edge Function `google-maps-proxy` deployed as version 8 with ORS Directions + Geocoding.
- Mobile UI route-provider marker corrected to `openrouteservice`; old Google Maps gate would have rejected ORS routes.
- Google Places Autocomplete is not included; device geocoder fallback is used.
- Android end-to-end test still required.
