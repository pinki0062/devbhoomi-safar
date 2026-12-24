# Devbhoomi Safar — mobile testing / regression register (24 December 2026)

## Standing testing rules
- Keep using the existing v377 Staging APK. Do not create another APK until the Owner has finished reporting issues and explicitly requests the final consolidated testing build.
- Repair Staging server/database/API defects in place whenever safe; verify the original failing path and report the actual result. Never change Production without separate permission, incur paid service costs, weaken security, or fabricate working data.
- The current APK has no Expo Updates/OTA dependency or configuration. Installed UI/native code cannot be remotely changed by this project today. Preserve UI fixes on the active branch and mark them **next APK**, not live-fixed.
- Append each new report, fix commit/deployment, exact verification, remaining blockers and physical phone result to this register or to a linked incident record. Never mark an issue closed merely because code compiles. Keep previous working features and user-approved requirements intact.

## Registered issues
| ID | Mobile report | Evidence / fix | Verified state | Still required |
| --- | --- | --- | --- | --- |
| QA-001 | Driver and Hotel Owner entry failed: single JSON object error | Staging declaration documents table was empty. Three existing approved Production documents copied exactly to Staging only; authenticated status tested. | Both declaration screens open on real phone (user screenshots). | Complete acceptance and registration test for each role. |
| QA-002 | Hotel/Driver declaration is clipped and difficult to scroll | Commit dd9322956a70357f1bf8cf2970f24e0f61fa800b removes fixed-height inner scroller; single page scroll, reset on entry/language, consent text wraps. | Source regression checks and Android JS bundle passed. | UI change is **next APK**; verify first/last lines, Hindi/English, consent and navigation on real phone. |
| QA-003 | Personal taxi booking fails with Edge Function non-2xx | Commit 93eeb69257cccfd18101d1a010b83873e6599ab2; Staging route proxy absent (404). Deployed v1 ACTIVE with JWT verification; free Staging excludes Google paid calls. Restored 91 existing master service areas (70 hilly/21 plain), exact comparison. | Endpoint present; real unauthenticated requests receive 401; five fixture tests passed. | Real authenticated ORS route/distance/time and fare; ORS credential/quota not confirmed. Approved eligible demo driver/vehicle absent. End-to-end booking not yet verified. |
| QA-004 | Sharing Driver pickup-area verification dependency | Existing undefined helper in route function: safe explicit 503 instead of runtime failure; see Staging incident record. | Guard fails closed; no unauthorized trip published. | Implement and verify exact authorized pickup area matching before closing. |

| QA-005 | Driver re-entry fails: column driver_documents.vehicle_id does not exist | Staging migration 20261224134500 driver_document_v377_compatibility adds exact vehicle link, expiry compatibility, fitness type, validity/approval guards; RLS unchanged. | Actual authenticated SQL projection and rollback fixture guards passed; migration recorded; no new security advisories. | Retry Driver in existing APK, add vehicle/docs and verify Admin review; remaining full onboarding/dispatch migration compatibility not certified. |
| QA-006 | Accepted declaration reopens at registration; user wants ability to check scrolling | Added read-only “Read declaration again” entry to partner panels, retaining accepted declaration/version and profile. | Source checks passed; first-time acceptance remains required. | Next APK: try both Driver/Hotel, reread full first/last lines without duplicate acceptance. |
| QA-007 | SOS local beep too quiet | Separate copy of existing waveform normalized by +4.18 dB, no clipping or timing changes; local audio prioritizes emergency with duckOthers at player volume 1; existing admin alarm asset unchanged. | PCM comparison and alarm regression tests passed. | Next APK: real phone speaker, actual media volume/audio output, background/second tap stop test; hardware/system volume cannot be overridden. |
| QA-008 | Repeated ad audio irritating | Added speaker mute/unmute per device using AsyncStorage, preserved across rotation/reopen, existing video controls retained, ads silenced during active SOS. | Preference persistence/race/failure tests and Android bundle export passed. | Next APK: actual video mute/unmute/reopen, SOS independence. |
| QA-009 | Driver document expiry date client regex was incorrectly escaped | Corrected ISO YYYY-MM-DD validation in backend source (existing APK still contains original regex). | Regression test passed. | Next APK: upload actual valid date, invalid date rejection, full registration. |

Staging incident: [maps route and service area setup](supabase/pending/staging_applied/20261224_maps_proxy_and_service_areas.md).

## Required final-build regression gate
1. Confirm exact active GitHub branch HEAD, reviewed change set, and no missing issue fix commits; do not use an older ZIP or branch.
2. Run the existing Node tests, including: `node --test tests/partner-declaration-scroll.test.mjs tests/maps-proxy-free-staging.test.mjs tests/local-emergency-alarm.test.mjs tests/sos-alarm-core.test.mjs tests/push-registration.test.mjs tests/sos-push-worker.test.mjs tests/mobile-ad-audio-and-sos-volume.test.mjs`.
3. Validate Expo config, dependency lock, Android bundle, and signed APK package/version/source; check Staging RPC/schema/function versions and permissions. Do not assume fixture tests prove live network calls.
4. Re-check all registered issues; confirm Hindi/English, declarations, logins, registration, taxi route/booking, sharing, parcel, hotel, Admin, safety and accepted rules. Distinguish physically tested, fixture-tested, and blocked items.
5. Build only one consolidated APK from verified HEAD after explicit approval. Owner tests all applicable issue IDs on real phone. Do not mark unresolved items as closed or declare Play Store readiness until verified.

### 24 December follow-up validation
56 Node tests passed (including original declaration, maps, SOS and new ad-audio/volume tests); Android JS bundle export succeeded. No APK build. Driver schema repair applied only to Staging; production and paid delivery unchanged. See `supabase/pending/staging_applied/20261224134500_driver_document_v377_compatibility.sql` for exact applied SQL. Legacy registration data/accepted versions were not reset. Existing v377 cannot display UI/audio edits until final APK.
