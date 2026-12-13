// Dynamic Expo config: preserve app.json and inject a restricted Android Maps SDK key at build time.
// Configure GOOGLE_MAPS_ANDROID_API_KEY as an EAS environment secret. Never commit the key.
const config = require('./app.json');
config.expo.plugins = [...(config.expo.plugins || []), '@react-native-community/datetimepicker'];
const androidMapsKey = process.env.GOOGLE_MAPS_ANDROID_API_KEY;
if (androidMapsKey) {
  config.expo.android = config.expo.android || {};
  config.expo.android.config = config.expo.android.config || {};
  config.expo.android.config.googleMaps = { ...(config.expo.android.config.googleMaps || {}), apiKey: androidMapsKey };
}
module.exports = config;
