# NaCaller → Supabase Auth session-exchange decision

Date: 18 Dec 2026
Project: Devbhoomi Safar
Branch: `feature/nacaller-auth-bridge`

## Result

**No supported, safe Supabase Auth session exchange has been established for the current NaCaller verification flow. Do not integrate NaCaller into customer Login yet.**

This is a design finding, not a production change. No Auth setting, provider setting, user identity, database object, deployed function, or app login code was modified. No paid NaCaller request was made.

## Evidence from current Supabase documentation

1. Supabase Phone Login documents `signInWithOtp({ phone })` followed by `verifyOtp({ phone, token, type: 'sms' })`. This is tied to Supabase's configured phone/SMS provider.
2. Supabase passwordless Magic Link / OTP documentation describes email-based Magic Links and email OTPs. Magic Links are explicitly email-only in that guide.
3. Supabase password-based Auth documents phone + password as a phone sign-in option. This requires a reusable password credential and is not acceptable as an invisible NaCaller bridge unless a separate design proves the credential is never exposed, never reusable by a client, and safely managed. No such supported exchange has been proven.
4. Supabase Auth describes custom OAuth/OIDC providers as requiring an OAuth2/OIDC-compatible identity provider. The current NaCaller integration has no demonstrated issuer, discovery document, or JWKS contract. Therefore it cannot currently be treated as a Supabase third-party OIDC provider.
5. The current live `nacaller-phone-verification` function v6 verifies with NaCaller and consumes a challenge. It does not create a Supabase Auth session.

Official references:
- https://supabase.com/docs/guides/auth/phone-login
- https://supabase.com/docs/guides/auth/auth-email-passwordless
- https://supabase.com/docs/guides/auth/passwords
- https://supabase.com/docs/guides/auth/custom-oauth-providers

## Rejected shortcuts

- Do not fabricate or hand-sign Supabase access/refresh tokens.
- Do not return the service-role key or NaCaller API key to the app.
- Do not create a permanent password and send it to the app as a session workaround.
- Do not treat a NaCaller `verified: true` response as a Supabase session.
- Do not auto-link a phone number to an existing email identity.
- Do not turn on Supabase Phone Provider, change Twilio settings, or deploy a replacement login path as an experiment in production.

## Safe paths still available for investigation

A. Keep Supabase's documented phone OTP flow and configure a supported SMS provider. This is the lowest-risk path for native Supabase phone sessions, but it does not meet the owner's preference for NaCaller-first login.

B. Ask NaCaller whether it offers a standards-compliant OIDC identity provider contract (issuer URL, discovery metadata, JWKS, stable subject, audience and signing-key rotation). Only if this exists should custom OIDC integration be evaluated against Supabase's current support.

C. Evaluate a separate trusted identity broker only if it can provide a documented, supported Supabase-compatible OIDC/JWKS contract. This introduces another service, operational cost, and security review; do not assume it is free or necessary.

D. Continue NaCaller verification only as a separate verified-phone feature, not as app authentication, until a supported session exchange exists.

## Existing project protections

- Keep current SMS Login code unchanged.
- Keep the three separate OTP systems (Taxi Ride, Hotel Check-in, Parcel Pickup/Delivery) unchanged.
- Keep existing email Auth users and sessions unchanged; no automatic identity linking.
- Keep production NaCaller function and Supabase settings unchanged.
- Do not trigger paid NaCaller calls or build an APK during this investigation.

## Next action

The next useful action is to obtain a written answer from NaCaller support about OIDC/OAuth2 support and its issuer/discovery/JWKS details. If NaCaller does not provide that contract, do not force an unsupported custom login bridge. Present the owner with the supported alternatives before any code or production changes.
