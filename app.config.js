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
// Firebase Android configuration is provided as a build-time file, never committed.
// The final push-enabled build must set DSAFAR_REQUIRE_ANDROID_PUSH=1.
const firebaseFile = process.env.DSAFAR_GOOGLE_SERVICES_FILE;
if (firebaseFile) {
  const fs = require('node:fs');
  let data;
  try { data = JSON.parse(fs.readFileSync(firebaseFile,'utf8')); }
  catch (_) { throw new Error('Invalid Android Firebase configuration file'); }
  const expected = config.expo.android.package;
  if (!data.project_info?.project_id || !data.project_info?.project_number ||
      !Array.isArray(data.client) || !data.client.some(client =>
        client.client_info?.android_client_info?.package_name === expected &&
        client.client_info?.mobilesdk_app_id)) {
    throw new Error('Android Firebase configuration does not match the Devbhoomi Safar package');
  }
  config.expo.android.googleServicesFile = firebaseFile;
} else if (process.env.DSAFAR_REQUIRE_ANDROID_PUSH === '1') {
  throw new Error('Push-enabled Android build requires DSAFAR_GOOGLE_SERVICES_FILE');
}
module.exports = config;
