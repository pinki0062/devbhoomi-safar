# Devbhoomi Safar v46 – Location Search Reliability

## इस version में
- Location field में typing के बाद पहले चुने हुए Place के latitude/longitude/Place ID को clear किया जाता है, ताकि बदले हुए address के साथ पुराना map pin गलती से save न हो।
- Google Places autocomplete request 350ms debounce के साथ भेजी जाती है, जिससे हर keystroke पर request नहीं जाती।
- पुराने request का response नए search results को overwrite नहीं कर सकता।
- Hindi/English app language के अनुसार Google Places suggestion language चुनी जाती है।
- Taxi, Parcel, Sharing Taxi और Hotel के existing flows बरकरार रखे गए हैं।

## Google Maps configuration
`.env.example` में `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` placeholder है। Live autocomplete, Place Details और Directions के लिए Google Cloud में संबंधित APIs, billing और Android app-restricted API key configure करना आवश्यक है। API key repository में commit न करें।

## Validation
- `node --check App.js`
- `node --check src/services/maps.js`
- `node --check src/services/backend.js`
- ZIP integrity test

Android/device E2E अभी नहीं किया गया है।
