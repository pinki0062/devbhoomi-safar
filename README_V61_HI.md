# Devbhoomi Safar v61 – Taxi Live Location

- Added secure per-booking driver GPS storage and RPCs.
- Driver can share foreground GPS for assigned rides in `driver_arriving` or `ongoing` status.
- Customer can request the latest driver point for their active booking and open it in Google Maps.
- GPS is sent approximately every 10 seconds or after 20 metres while the app remains active.
- Customer location response flags points older than 2 minutes as stale.
- Direct table access is revoked; updates/reads are restricted by booking ownership and admin permission.

## Limitations
- This is foreground-only tracking; it does not promise background tracking after the app is closed or suspended.
- Customer must tap View Driver Live Location to fetch the latest point; this is not yet a continuously refreshing map screen.
- Google Maps API key is not required for the coordinate link, but full in-app route/maps integration still needs the deferred Google Maps setup.
- Test with separate real Customer and Driver accounts before production.
