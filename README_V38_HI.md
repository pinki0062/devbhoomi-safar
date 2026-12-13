# Devbhoomi Safar v38

v38 में Driver Documents UI को v37 के live private storage workflow के अनुरूप किया गया है। 10 MB से बड़ी फाइल चुनने पर picker स्तर पर चेतावनी मिलती है और पुराना भ्रामक future-setup संदेश हटाया गया है।

मुख्य project source: `App.js`, `src/services/backend.js`, `src/services/maps.js`।

Database में v37 के migrations पहले से live Supabase पर लागू हैं। v38 में कोई नया database migration नहीं है।

जाँच: `node --check App.js` और `node --check src/services/backend.js` पास। Android/Expo runtime test अंतिम चरण में होगा।
