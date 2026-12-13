# Admin Secret Entry – Deployment Checklist

1. Supabase Dashboard → Edge Functions → Secrets में `ADMIN_ENTRY_CODE` नाम का secret बनाएँ। Code मजबूत रखें और इसे APK/Git/Chat में न रखें।
2. `admin-secret-entry` Edge Function deploy करें और JWT verification चालू रखें।
3. Mobile app में `verifyAdminSecretEntry()` इसी function को invoke करता है।
4. Function signed-in user token सत्यापित करता है, Secret Code मिलाता है और `get_my_admin_access()` से active Owner/Operator role जाँचता है।
5. बिना secret सेट किए function जानबूझकर access deny करेगा।
