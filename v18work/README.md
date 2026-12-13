# Devbhoomi Safar

This ZIP keeps the previous app files and adds backend wiring in `App.js` and `src/services/backend.js`.
The previous App.js is preserved at `backup/App.before_role_integrations.js`.

Read `INTEGRATION_STATUS_HI.md` before testing. It lists what is wired and what still needs provider credentials, server functions, or live verification.

Run `npm install`, then `npx expo start -c`. Supabase Phone Auth/SMS provider must be enabled. Never add a Supabase service_role key to the mobile app.
