# Fare Calculator v308

- Admin-entered per-km rate remains sourced from active fare_rules.
- Local quote now accepts Google route duration minutes and includes explicit calculator fields in the server quote response.
- Formula shape: (Base + Distance × Per-KM + Time component) × Surge + GST, then waiting/night/toll/parking/permit add-ons.
- Current system defaults are time component ₹0, surge 1.0x, GST 0%; these are deliberately neutral defaults because no approved values/tax treatment were supplied. Base/minimum and per-km continue to come from Admin fare_rules.
- The new migration must be applied to Supabase before this client can use the new RPC signature.
- This migration updates the local fare quote endpoint only; outstation Personal and Sharing server fare paths still require conversion to the same central calculator before claiming full fare unification.
