# Step 2 — Maestro Staging Robot

This is a checked-in QA suite only: **44 case-specific UI probes + 13 reusable helpers; 100 acceptance IDs mapped**. 56 IDs have no safe executable UI flow yet; they remain explicitly blocked with required evidence in case-map.json. Some UI probes are navigation smoke checks, others exercise validation and state transitions. No UI probe alone can mark a full acceptance case PASS. No tests have been executed on a device for this commit. This is not a release sign-off.

The current source reviewed is App.js blob d659a47d02bc7249117b97b0ec0f67d77dba931c, from checkpoint 874a3cb5df70ef471eed6c5b268180d1244d9bc5. Driver and Hotel registration are single-submit screens, with verified phone read-only; DRIVER-02 still requires personal and vehicle fields, commercial permit and a single submit control on one screen. Driver-03 and Hotel-02 require the verified phone instead of a duplicate mobile input. Hotel-03 verifies opening the property-category dropdown, selecting Homestay locally and the address field. These source-reviewed selector updates are **not** device test outcomes. The workflow pins both extracted registration screens as well as App.js; public flows and all 100 case IDs are unchanged.

## Run order
1. Run `python3 qa/maestro/run.py --check` in the repository. This checks 100 stable IDs, mapping integrity, JSON-compatible YAML commands, helper references, and fail-closed status. It does not validate Maestro execution against an Android device.
2. Obtain one signed **Staging** APK that includes the ad picker fix, plus its trusted build receipt (SHA-256, full source_commit, numeric version_code, package, staging_project_ref). Do not reuse an older artifact. Keep the same SHA throughout the round. Staging project: skjrjqavyarvvqbuveyn. Never run against live project azxlgjqxhncamdykdzjn.
3. Install that exact single APK on an isolated Android test device, with no real customer data. Install Maestro, adb, aapt, apksigner, Git and Python 3.11+. The runner does not install APKs or start builds. It validates installed APK bytes and the staging-target bundle before launching any flow. Any check that cannot prove identity stops the run.
4. Choose one disposable profile per run: public (clears app package state), customer (pre-enrolled test customer), driver (approved test driver with vehicle), driver-new (test driver mobile before declaration), driver-registration (accepted declaration but no driver profile), driver-no-vehicle (approved test driver without vehicle), hotel (approved test hotel with room), hotel-new (test hotel owner before declaration), hotel-registration (accepted declaration, no hotel), admin-owner (test owner only). Device must use an isolated test account matching role. Do not reuse real customer credentials. No real OTP call, payment, SOS, booking, publish or approval operation is automated by these probes. LOGIN-07 logs out a disposable customer only with MAESTRO_QA_ALLOW_LOGOUT=1 and runs last.
5. Owner credentials supplied securely as process environment variables MAESTRO_QA_ADMIN_EMAIL, MAESTRO_QA_ADMIN_PASSWORD and MAESTRO_QA_ADMIN_CODE. Never commit credentials, pass them on command line, or upload screenshots/logs containing secrets. Maestro automatically imports MAESTRO_ environment variables. Set them via a private host secret mechanism. No credentials are provided here.
6. For LOGIN-09 generate synthetic files using `bash qa/maestro/prepare-picker-fixtures.sh ./private-picker-fixtures`. Put the two exact files in the isolated device Downloads folder (e.g. adb -s SERIAL push each file to /sdcard/Download/). Use English Android system locale; the document-picker layout may vary by device. Confirm both files are visible and set MAESTRO_QA_PICKER_FIXTURES=1. This test selects PNG and MP4, checks media type/count, removal, cancel, and empty-save rejection; it never saves or publishes an advertisement. Real 20-second rotation, video audio and publishing/delete integrity still require controlled fixture tests.
7. Execute per profile, e.g.:

```bash
python3 qa/maestro/run.py --run --apk /private/candidate.apk \
  --receipt /private/trusted-build-receipt.json --device SERIAL \
  --profile public --confirm-disposable-staging \
  --report /private/dsafar-public-results.json
```

Optional `--case LOGIN-09` selects matching cases from the chosen profile. Run all relevant profiles separately, never overwrite previous reports. The receipt must originate from the verified build; do not construct an unverified receipt just to bypass checks. Candidate source must include Step 1 and preserve the reviewed App.js selector blob. Re-review mapping when App.js changes.

## Evidence / interpretation
- UI_PASS_ONLY = Maestro returned zero; not an acceptance PASS.
- UI_FAIL = UI test failed; triage product vs locator, device or fixture issue.
- UI_EXECUTION_ERROR = tool or timeout.
- BLOCKED_NO_SAFE_UI_FLOW = no authorized, fixture-specific UI flow yet.
- BLOCKED_PREREQUISITES = required secure env/fixture missing.
- NOT_RUN = no execution.
- Every report keeps all 100 IDs, with acceptance NOT_CERTIFIED; actual backend, provider, race, device and external checks must be independently recorded.
- Maestro itself can create device/video/debug logs. The runner discards CLI stdout/stderr, uses a private temporary working directory, and saves only status metadata. Do not share unredacted Maestro diagnostic directories (including ~/.maestro) or the screen contents of authentication flows.
- Fixture preparations, provider tests, API/SQL concurrency checks and Test Lab integration are separate work, not included as fake passing cases. Firebase Test Lab does not automatically execute arbitrary Maestro YAML as an instrumentation test; Step 3 must establish a supported runner/execution route and confirm available free quota before triggering anything.
- No app source, migrations, production database, workflow or APK is modified by this suite.
