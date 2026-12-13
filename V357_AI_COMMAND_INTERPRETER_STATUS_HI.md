# Devbhoomi Safar v357 – AI Command Interpreter (Source Update)

## इस अपडेट में
- Android `versionCode` 356 से 357 किया गया; Package ID `com.devboomisafar.app` सुरक्षित है।
- नया Supabase Edge Function `admin-interpret-ad-command` जोड़ा गया। यह Hindi/English प्राकृतिक भाषा की कमांड को `create`, `pause`, `delete`, `report` या `unknown` में वर्गीकृत करता है।
- Function केवल authenticated Admin Owner/Operator को स्वीकार करता है और OpenAI key server-side `OPENAI_API_KEY` Secret से पढ़ता है।
- App अब keyword-only command detection के बजाय AI intent result पर कार्य करता है। Existing ad database helpers और Admin approval workflow कायम हैं।
- Delete पर user confirmation अनिवार्य है; create विज्ञापन Pending/Inactive Draft ही रहता है। AI intent parser स्वयं कोई database mutation नहीं करता।
- स्पष्ट YYYY-MM-DD dates ही schedule fields में जाती हैं; अस्पष्ट relative dates अनुमान से लागू नहीं की जातीं।

## Deployment prerequisites
- Supabase में `admin-interpret-ad-command` Edge Function deploy करना होगा।
- `OPENAI_API_KEY` Secret और Supabase URL/Anon configuration आवश्यक हैं।
- Existing `admin-generate-ad-copy` तथा `admin-generate-ad-image` functions भी deployed और configured होने चाहिए।
- Admin role/RPC permissions और Storage upload policy का live परीक्षण आवश्यक है।

## अभी सत्यापित नहीं
- इस container में complete Expo dependency tree उपलब्ध नहीं है; JSX/TypeScript full compile verify नहीं हुआ।
- Supabase Edge Function deployment, OpenAI network call, ad creation/pause/delete/report, image upload और scheduling का live test नहीं हुआ।
- Android APK build और physical-device test नहीं हुआ।
- इसलिए v357 को Green Signal या production-ready नहीं माना जाएगा।
