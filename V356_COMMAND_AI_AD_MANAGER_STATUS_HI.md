# Devbhoomi Safar v356 – Command AI Advertisement Manager

## Source changes
- Android versionCode: 356. Package ID remains `com.devboomisafar.app`.
- Existing v355 command-based AI copy draft flow retained.
- Command handler now supports: create a platform ad draft, pause an already-approved active ad by matching its title/message, request permanent deletion (with a confirmation prompt), and show total/active/pending/paused counts.
- New ad creation attempts AI banner generation and upload using the existing `admin-generate-ad-image` Edge Function and `uploadAdminAdImage` helper. If image generation/upload fails, copy draft creation continues and the UI reports that the banner is missing.
- Commands may include one or two `YYYY-MM-DD` dates to set start/end. Invalid dates and reversed date ranges are rejected.
- Public publication remains behind the existing Admin approval flow. Pending ads are not automatically rejected by a pause command; the app reports they are already inactive.

## Important limits
- Command understanding is currently keyword/title matching in the app, not an unrestricted ChatGPT agent. Hindi/English synonyms outside supported keywords may not be recognized.
- Date parsing supports explicit `YYYY-MM-DD` only; natural phrases such as "next Monday" are not interpreted.
- Performance reporting currently shows database record counts only, not impressions/clicks/conversion analytics.
- Edge Functions, OpenAI secret, Supabase permissions and live network operations are not verified in this environment.
- No APK build or Android device test has been performed.
