# Devbhoomi Safar v46 – Location Search Reliability

- Editing a previously selected location clears its stale coordinates and Google Place ID.
- Google Places autocomplete is debounced by 350ms to reduce API requests.
- Older asynchronous responses cannot overwrite newer search results.
- Autocomplete language follows the app's Hindi/English selection.
- Existing Taxi, Parcel, Sharing Taxi and Hotel workflows are retained.

Live Google Places/Details/Directions require the relevant Google Cloud APIs, billing, and an app-restricted key configured through `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY`. Do not commit the key to source control.

Validation: Node syntax checks for App.js, maps.js and backend.js; ZIP integrity check. Android/device E2E has not yet been performed.
