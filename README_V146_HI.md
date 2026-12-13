# Devbhoomi Safar — v146

मौजूदा v145 project का incremental source update। इसमें live Supabase के deployed hotel room inventory RPC की migration snapshot जोड़ी गई है ताकि archive और live function definition का अंतर कम हो।

- Android package: `com.devbhoomisafar.app`
- Expo/EAS: Android APK preview और Android AAB production profiles मौजूद
- Backend: Supabase project `azxlgjqxhncamdykdzjn`
- Hotel booking hold expiry: live pg_cron job हर मिनट चलता है
- Payment gateway: अभी pending; अंतिम चरण में
- E2E booking tests: user के निर्देश पर app पूर्ण होने तक स्थगित

Platform sync की सीमाएँ और सत्यापित स्थिति `PLATFORM_SYNC_STATUS_V146_HI.md` में हैं। पुराने source को हटाया/replace नहीं किया गया है।
