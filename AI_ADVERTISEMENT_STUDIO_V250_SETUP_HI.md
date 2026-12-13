# v250 – AI Advertisement Studio (source update)

## Included
- Admin ad form now includes an AI prompt field and “AI से विज्ञापन लिखवाएँ” action.
- AI copy generation runs through a Supabase Edge Function, checks the signed-in user and `get_my_admin_access`, and keeps the provider key server-side.
- Generated title/message are placed into the existing ad form. Existing save flow still creates a pending/inactive ad; admin approval is required before publication.
- Admin can still select an image from the phone gallery.

## Required Supabase setup
1. Set Edge Function secret `OPENAI_API_KEY` in Supabase. Never put this key in the app or share it in chat.
2. Deploy `supabase/functions/admin-generate-ad-copy` with JWT verification enabled.
3. Ensure the signed-in account has active Admin access through the existing `get_my_admin_access` RPC.

Example CLI command (run from project root):
`supabase functions deploy admin-generate-ad-copy`

Then set the secret using the Supabase Dashboard Edge Function Secrets screen or `supabase secrets set OPENAI_API_KEY=...`.

## Not included / not verified
- AI image generation is not yet connected. Admin can upload/select their own image.
- No APK was built or device-tested in this source update.
- AI-generated copy must be reviewed for factual accuracy before approval.

## v251 – AI बैनर इमेज (अतिरिक्त)
- Admin स्क्रीन में “AI से बैनर इमेज बनाएँ” विकल्प जोड़ा गया है।
- नया Edge Function: `supabase/functions/admin-generate-ad-image`.
- Function पहले Supabase session और `get_my_admin_access` से Admin अधिकार जाँचता है, फिर server-side `OPENAI_API_KEY` से `gpt-image-1` इमेज बनाता है। API key ऐप में नहीं रखी जाती।
- इमेज PNG base64 के रूप में ऐप को लौटती है; विज्ञापन सेव करते समय मौजूदा `uploadAdminAdImage` उसे `advertisement-images` Storage bucket में अपलोड करता है।
- Edge Function deploy: `supabase functions deploy admin-generate-ad-image` (JWT verification enabled रखें)।
- दोनों AI Functions के लिए वही Supabase Edge Function Secret `OPENAI_API_KEY` चाहिए।
- AI image generation के लिए OpenAI API billing/usage charges लग सकते हैं।
- यह source-only update है; Edge Function deploy, API key setup, APK build और वास्तविक डिवाइस परीक्षण अभी बाकी हैं।
- Generated image 1536×1024 landscape है, exact 1000×300 नहीं; UI इसे banner frame में crop/cover करता है।
