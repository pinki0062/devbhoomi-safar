# Devbhoomi Safar v278 — 3D Vehicle UI

## Included
- Local Taxi vehicle selection changed from plain text buttons to a two-column 3D image-card layout.
- Four Local Taxi choices: scooter, bike, car, auto.
- Selected vehicle receives an orange highlight and check mark.
- Outstation vehicle choices use 3D thumbnails.
- Sharing Taxi results display a 3D thumbnail selected from the returned vehicle type/category/name where available, plus available-seat count.
- Added local PNG assets under `assets/vehicle3d/`.

## Preserved
- Existing vehicle keys/values and booking callbacks are unchanged.
- Existing sharing search, seat selection, fare cutoff and booking logic are unchanged.
- Android package remains `com.devboomisafar.app`; versionCode remains 278.

## Validation
- ZIP integrity checked.
- App config package/version checked.
- Source references for all eight image assets checked.
- No APK/device UI test is claimed. Run an Android build and test Local Taxi selection and Sharing Taxi results on-device.
