# Devbhoomi Safar v26 backup

This bundle starts from the full project source archive v20 and includes the Admin backend migrations and release notes gathered from the subsequent v21–v25 backup chain, plus the live v26 Ads/Fare Rules/Service Areas migrations.

Before applying migrations to another project, inspect the existing schema and apply them in dependency order. This is not a blank-database bootstrap. Never place a Supabase service-role key in the mobile app.

Latest live backend additions: see `ADMIN_ADS_FARES_SERVICE_AREAS_V26_HI.md`.
