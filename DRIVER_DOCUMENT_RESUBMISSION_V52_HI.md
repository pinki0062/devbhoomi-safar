# Devbhoomi Safar v52 — Driver Document Re-submission

- Driver Documents screen now explains the latest-document approval rule and the temporary offline/pending effect of replacing a required document.
- Document history status is displayed in Hindi and English; rejected entries explicitly tell the driver to upload a fresh copy.
- Database approval checks use the latest submitted Licence, RC and Identity record for each required type, plus at least one Admin-approved vehicle.
- Uploading a new required document while a driver is approved automatically moves the profile to Pending, takes the driver offline and deactivates vehicles until Admin re-approves the profile.
- Rejected required documents also return an approved driver to Pending/offline (v51 behavior).
- Existing approved profiles are not bulk-modified by this migration.

Validation: JavaScript syntax and ZIP integrity checks only. Expo/Android end-to-end testing remains scheduled for the final testing phase.
