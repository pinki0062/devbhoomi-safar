# v246 Admin Logo Five-Tap Fix

- Admin Secret Entry खोलने के लिए Home screen के brand logo/title पर लगातार 5 taps की window 5 seconds रखी गई है।
- Logo और title एक ही बड़े touch target में हैं; hitSlop भी रखा गया है।
- Secret Code validation Supabase Edge Function `admin-secret-entry` से ही होती है; APK में secret code hardcode नहीं है।
- Android versionCode 246 किया गया है।
- यह source update है; नया APK build और वास्तविक device test अभी बाकी है।
