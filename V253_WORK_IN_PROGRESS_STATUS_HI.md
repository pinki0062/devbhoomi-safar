# Devbhoomi Safar v253 — Work in Progress

आधार ZIP: Devbhoomi-Safar-v252-AI-Advertisement-Studio-Menu-Fix.zip

## इस पैकेज में क्या बदला
- Sharing Seat + Parcel Capacity का implementation plan जोड़ा गया।
- Draft-only SQL migration जोड़ा गया: `supabase/migrations/20261207_sharing_seat_layout_parcel_capacity_v253_draft.sql`.
- लाइव Supabase schema को केवल read-only तरीके से जाँचा गया।

## क्या अभी नहीं हुआ
- App.js / backend.js में नया Seat Map या public trip feed लागू नहीं है।
- Driver capacity और cargo-zone UI लागू नहीं है।
- नई booking / parcel RPC functions और RLS policies अभी नहीं बनी हैं।
- Production Supabase पर कोई बदलाव नहीं किया गया।
- APK build और end-to-end QA नहीं हुआ।

## सुरक्षा
इस ZIP के draft migration को Supabase SQL Editor में चलाना मना है। पहले paired RPC/security migration, legacy compatibility, RLS review और test database validation जरूरी हैं।

## ज्ञात अनिर्णीत नियम
₹800 बनाम ₹600 minimum driver earning का नियम अभी तय नहीं है; इसे code में लागू नहीं किया गया।
