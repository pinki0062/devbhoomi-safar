# v305 RTO Fare Defaults – Implementation Status

- Added initial Admin fare-rule records for the published RTO rates (plain/hilly × applicable AC/Non-AC class) using the existing `fare_rules` table.
- Existing Admin Fare Management save/edit RPC remains the write path and continues to enforce `fare_management` permission.
- Removed driver-entered plain/hill/waiting rate fields from the vehicle form and vehicle insert payload.
- Android versionCode: 305.

## Important integration gap (not release-ready)
The customer quote and sharing-trip SQL paths still need to be unified to select the Admin RTO class (including AC/Non-AC) assigned to each approved vehicle. The current customer vehicle selector still uses operational vehicle types, and the app does not yet provide the Admin approval UI to assign the RTO class/AC flag to a vehicle. Therefore this patch is a partial source update, not a complete fare-system release; do not build or deploy as production until those integrations and Supabase migration are applied and tested.
