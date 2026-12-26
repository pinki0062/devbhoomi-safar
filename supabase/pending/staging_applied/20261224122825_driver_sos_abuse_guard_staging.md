# Staging-only Driver SOS abuse guard (2026-12-24)
- Existing free staging project only; migration 20261224122825. Production untouched; no worker enabled.
- Candidate SQL was exercised in disposable PGlite PostgreSQL 19 with only the psql fixture directives and isolated database-name check adapted. All role/recipient/replay/customer regression assertions passed; PostgreSQL 17 concurrent fixture is also required by APK CI.
- Staging precondition: no SOS, tokens, queue, readiness, cron jobs; verified exact before hashes and existing ACL.
- After: driver function md5 13f90b37fef75e6fba72180424addfab. Customer function md5 unchanged 1a6b3a780e8deba1958fcc36a4b77e8d. Anon cannot execute; authenticated retains execution, direct authorization remains in RPC.
- Rolled-back staging checks: synthetic non-owner/invalid trip and missing trip rejected; no records or outbound jobs created.
- Queue, incident, token, readiness and cron counts remain zero. Security advisors continue to show the previous private-readiness RLS info, security-definer warnings and leaked-password warning; no new category.
- Actual device playback, notification permissions, physical sound, background push enrollment and real delivery remain unverified. Do not enable real push.
