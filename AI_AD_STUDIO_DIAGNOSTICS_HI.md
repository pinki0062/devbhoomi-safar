# AI Advertisement Studio – निदान (v278)

## जाँची गई स्थिति
- Supabase project ACTIVE_HEALTHY है।
- `admin-generate-ad-copy` और `admin-generate-ad-image` दोनों Edge Functions ACTIVE हैं और JWT verification enabled है।
- 08 Dec 2026 के अनुरोधों में दोनों Functions ने HTTP 502 लौटाया। इसलिए केवल Function deployment missing होना इस error का कारण नहीं है।
- Edge Function logs में upstream OpenAI response का विवरण पहले दर्ज नहीं था। इस ZIP में ऐप अब Edge Function के response body और HTTP status को पढ़कर वास्तविक error दिखाएगा, generic `Edge Function returned a non-2xx status code` नहीं।

## अगला परीक्षण
1. इस source से नया APK build/install करें।
2. Admin → Advertisement Studio में AI copy और AI banner अलग-अलग चलाएँ।
3. जो HTTP status और OpenAI error दिखे, उसी के अनुसार Secret/API billing/model access ठीक करें।

## ध्यान दें
AI generation को सफल घोषित नहीं किया गया है। Supabase में OPENAI_API_KEY की validity, OpenAI API billing/quota और `gpt-image-1` model access को वास्तविक अनुरोध से जाँचना बाकी है। API key ऐप में न रखें।
