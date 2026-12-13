# Devbhoomi Safar — Inventory Date Range Fix v147

तारीख: 01 December 2026

## समस्या
Hotel Owner inventory loader में `YYYY-MM-DD` date को local midnight (`new Date(fromDate + 'T00:00:00')`) के रूप में parse करके बाद में `toISOString()` किया जा रहा था। UTC+ timezone में ISO conversion calendar date को पीछे कर सकता है, जिससे 30-day inventory query का exclusive end गलत हो सकता था।

## सुधार
- Default start date अब device की local calendar date से बनती है।
- Date-only input को strict `YYYY-MM-DD` format और वास्तविक calendar date के रूप में validate किया जाता है।
- End date UTC calendar arithmetic (`Date.UTC`) से निकाली जाती है; local timezone conversion नहीं होता।
- Requested window 1 से 90 पूरे दिनों तक सीमित है; invalid day input पर 30 दिन default है।
- Query में `gte(stay_date, fromDate)` और `lt(stay_date, toDate)` बरकरार हैं, इसलिए end date exclusive है।

## दायरा
यह केवल client-side date calculation fix है। कोई Supabase schema, RPC, booking row या inventory value नहीं बदली गई। कोई Customer/Owner test booking नहीं बनाई गई।

## Validation
- `node --check src/services/backend.js` पास।
- Date arithmetic का UTC+05:30 और UTC- timezone से स्वतंत्र होना source-level पर जाँचा गया।
- Expo device/runtime validation अभी बाकी है।
