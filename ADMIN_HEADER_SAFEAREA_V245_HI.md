# v245 Android Header + Admin Entry Fix

- Android StatusBar is explicitly non-translucent; app header starts below the system status bar.
- Removed the duplicate StatusBar.currentHeight padding that was incorrectly added inside the app header.
- Increased brand logo to 48dp and brand touch target to at least 220x56dp.
- Existing five-tap Admin Secret Entry and server-side Supabase verification are retained.
- No Google Maps, GPS, booking, or backend service logic changed.
- Must install v245 APK to verify on the physical phone; a source ZIP alone does not change an installed APK.
