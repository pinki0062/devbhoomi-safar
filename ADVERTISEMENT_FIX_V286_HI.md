# Devbhoomi Safar v286 – Advertisement fixes

- Home advertisement feed is limited to four approved/active ads and rotates every 20 seconds.
- Poster uses full image area with contain sizing to avoid cropping.
- Advertisement message is animated; bottom ticker animation no longer restarts on each slide.
- Admin ad list includes permanent per-ad delete with a confirmation prompt.
- New Supabase migration: `20261209000100_admin_delete_advertisement.sql`.

## Deployment and verification notes
- Apply the new Supabase migration before testing Delete.
- Verify Storage cleanup, RLS/admin authorization, ad carousel, poster URLs, and both tickers on a real Android device.
- This source change does not prove Supabase migration deployment or real-device behavior.
