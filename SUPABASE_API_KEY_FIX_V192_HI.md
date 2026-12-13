# Devbhoomi Safar – Supabase API Key Fix v192

## Finding
The Supabase project is `azxlgjqxhncamdykdzjn` and is active. The publishable key returned by the connected Supabase project is:

`sb_publishable_9lgvEkzwMY2pAOdxEjxiEw_xNrTtR_n`

The v190 app source contained a case mismatch in the key (`...9lgVek...` rather than `...9lgvEk...`). Publishable keys are case-sensitive. This mismatch explains the app's `Invalid API key` error and why panel data/navigation could not proceed.

## Change
Updated `src/services/supabase.js` to use the exact active publishable key. No service-role or secret key is used in the mobile app.

## Verification limitation
The source value was compared character-for-character with Supabase's active publishable key listing. A direct REST network smoke test could not be completed in this runtime because DNS resolution failed. A new APK must be built and tested on the Android phone to verify the live connection and panel behavior.
