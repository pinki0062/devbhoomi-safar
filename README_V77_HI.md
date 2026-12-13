# Devbhoomi Safar — v77 Combined Integration

यह ZIP v76 के मौजूदा project को सुरक्षित रखते हुए v77 in-app notifications integration जोड़ता है।

- Existing hotel, taxi, driver, admin, tour, parcel, ads, maps, and Supabase modules preserved.
- Customer/Driver/Hotel Owner panels में in-app notifications inbox.
- Admin Owner panel में inbox; Operator permissions remain restricted.
- Per-user notification fetch and mark-as-read use existing Supabase RLS.
- See `NOTIFICATIONS_IN_APP_V77_HI.md` for validation and remaining live-integration steps.

**Important:** Expo Snack पर live publish/sync इस ZIP से अपने-आप नहीं होता। SMS OTP, Android push delivery, Maps API credentials, and device build require live provider/device configuration and testing.
