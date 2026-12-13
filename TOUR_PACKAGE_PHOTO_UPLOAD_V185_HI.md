# Devbhoomi Safar v185 — Tour Package Photo Upload

## बदलाव
- Admin Tour Package form में Gallery से 16:9 फोटो चुनने का विकल्प।
- JPG/PNG/WEBP, अधिकतम 5 MB।
- `tour-package-images` private Supabase Storage bucket।
- Storage upload केवल `booking_management` permission वाले Admin को; object path में उसी Admin का UID अनिवार्य।
- `admin_set_tour_package_image` SECURITY DEFINER RPC permission जाँच, path ownership validation और audit log लिखता है।
- Customer app केवल active और approved package की फोटो के signed URL प्राप्त करती है; URL 15 मिनट के लिए है।
- Package Detail Screen पर फोटो दिखाई जाती है।
- Existing tour package approval ही photo को customer-facing बनाता है; अलग photo-review queue नहीं बनाई गई।

## Validation
- `node --check src/services/backend.js`: PASS
- TypeScript `transpileModule` App.js JSX diagnostics: 0
- Supabase migrations applied successfully: `tour_package_private_images_and_approval_access`, `admin_tour_package_image_update_rpc`, `fix_tour_package_image_audit_columns`.

## सीमाएँ
- वास्तविक Android Gallery selection/upload और signed image rendering अभी device पर E2E test नहीं हुआ।
- कोई production package photo upload नहीं की गई।
- यह source checkpoint है, APK नहीं।
