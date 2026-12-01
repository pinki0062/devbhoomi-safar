# Devbhoomi Safar — Inventory Date Range Fix v147

तारीख: 01 December 2026

## समस्या
Hotel Owner inventory loader में `YYYY-MM-DD` date को local midnight के रूप में parse करके `toISOString()` किया जा रहा था। UTC+ timezone में ISO conversion calendar date को पीछे कर सकता था, जिससे 30-day inventory query का exclusive end गलत हो सकता था।

## सुधार
- Default start date अब device की local calendar date से बनती है।
- Date-only input strict `YYYY-MM-DD` और वास्तविक calendar date के रूप में validate होता है।
- End date UTC calendar arithmetic से निकलती है; local timezone conversion नहीं होता।
- Requested window 1 से 90 पूरे दिनों तक सीमित है; invalid day input पर 30 दिन default है।
- Query का `gte(stay_date, fromDate)` और `lt(stay_date, toDate)` व्यवहार बरकरार है।

## दायरा और जाँच
- केवल `src/services/backend.js` client-side date calculation बदली गई।
- Supabase schema/RPC/data नहीं बदले; कोई test booking नहीं बनाई।
- `node --check src/services/backend.js` और `node --check index.js` पास।
- `App.js` JSX transpile diagnostics: 0।
- ZIP integrity check पास।
- Expo device/runtime validation बाकी है।

## Platform status
यह GitHub branch अभी भी partial source import है। यह document v147 change record है; पूर्ण Expo source upload और Expo Snack publish अलग से बाकी हैं।