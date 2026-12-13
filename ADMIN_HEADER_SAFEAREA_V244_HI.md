# v244 Header Safe Area + Admin Tap Target Fix

- Android top header now adds StatusBar.currentHeight spacing so the brand row sits below the phone status icons/time.
- Brand lockup touch target increased (52dp minimum height, larger logo and padding) so the five-tap Admin Secret Entry is practical.
- Existing five-tap Admin secret flow and Supabase verification are retained.
- Google Maps/backend implementation not modified.
- This is a source patch; install a newly built APK to verify on-device.
