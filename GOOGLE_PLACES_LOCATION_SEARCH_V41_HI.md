# Devbhoomi Safar v41 – Google Places Location Suggestions

## Added
- Shared location autocomplete UI for fields named `pickup`, `drop`, and `address` (Taxi local/outstation, Parcel, driver shared-trip pickup/drop, Hotel Owner registration address).
- Uses Google Places Autocomplete (India country restriction) and Place Details after the user selects a suggestion.
- Saves selected formatted address, latitude, longitude and Place ID in form state; Parcel additionally stores selected coordinate/place metadata in `parcel_details` JSONB without a database schema change.
- Manual text entry remains available when no suggestion is shown or API key is not configured.
- Existing Google Directions route function remains unchanged.

## Required Google Cloud setup
Set `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` in the Expo environment. Enable the applicable Google Maps Platform APIs for Places Autocomplete/Place Details and Directions; restrict the key to the required APIs and app identifiers. Google billing and account configuration are external prerequisites. The source `.env.example` intentionally contains no real key.

## Important limitations
- No Google API key was supplied/configured in this work session, so live network suggestions have not been tested. Without a key, the input remains manually usable.
- Places API availability, billing, quota and coverage are controlled by Google; not every informal/local place name is guaranteed to return a result. Manual address remains the fallback.
- Hotel customer discovery currently selects from approved hotel records; this change autocomplete applies to address inputs, not a new map-based hotel search screen.
- Coordinates/place IDs for Taxi are currently kept in the form state; the existing taxi booking RPC schema has not been expanded to persist them. Parcel metadata is persisted in its existing JSONB field.
- No Android runtime/E2E test yet; mobile testing remains for the final phase as requested.
