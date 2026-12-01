# Devbhoomi Safar — Platform Sync v146 (1 Dec 2026)

- v146 local archive contains the existing Expo Android app source/config and an added migration snapshot for the already-deployed hotel inventory RPC.
- Android package: com.devbhoomisafar.app. EAS preview builds APK; production builds AAB.
- Live Supabase project azxlgjqxhncamdykdzjn: inventory RPC execute privilege verified (authenticated=true, anon=false, public=false); hotel hold expiry cron is active every minute.
- Read-only audit found one pending test hotel, one active room, 30 inventory dates, and no hotel booking group records.
- No booking tests or customer/owner actions were run, per user direction.
- Payment gateway integration remains deferred until the non-payment modules are complete.
- Important: this GitHub branch is still a partial source import, not the complete app source. This commit adds the v146 SQL snapshot and status note only; it does not claim full source sync.
- Expo Snack workspace was not directly published/updated; current tools do not expose an Expo Snack write connector.
- Do not replay the whole migration folder against live Supabase. The SQL file is a source snapshot of a function already deployed live.
