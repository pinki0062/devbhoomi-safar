import * as Location from 'expo-location';
import { supabase } from './supabase';
import {routeResponseError} from './routeResponseError.mjs';

function formatAddress(parts = []) { return parts.filter(Boolean).join(', '); }

// Convert both provider formats into a common [{ latitude, longitude }] path.
// Google Routes returns an encoded polyline; ORS returns GeoJSON [longitude, latitude] pairs.
function decodeGooglePolyline(encoded) {
  if (typeof encoded !== 'string' || !encoded) return [];
  const points = [];
  let index = 0;
  let latitude = 0;
  let longitude = 0;
  while (index < encoded.length) {
    let result = 0;
    let shift = 0;
    let byte;
    do {
      if (index >= encoded.length) return [];
      byte = encoded.charCodeAt(index++) - 63;
      if (byte < 0 || byte > 63) return [];
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    latitude += (result & 1) ? ~(result >> 1) : (result >> 1);

    result = 0;
    shift = 0;
    do {
      if (index >= encoded.length) return [];
      byte = encoded.charCodeAt(index++) - 63;
      if (byte < 0 || byte > 63) return [];
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    longitude += (result & 1) ? ~(result >> 1) : (result >> 1);
    points.push({ latitude: latitude / 1e5, longitude: longitude / 1e5 });
  }
  return points;
}

function normalizeRouteGeometry(geometry) {
  // Current google-maps-proxy v14 returns an array of { latitude, longitude } points.
  if (Array.isArray(geometry)) {
    return geometry.filter(point => point && Number.isFinite(Number(point.latitude)) && Number.isFinite(Number(point.longitude)) && Math.abs(Number(point.latitude)) <= 90 && Math.abs(Number(point.longitude)) <= 180)
      .map(point => ({ latitude: Number(point.latitude), longitude: Number(point.longitude) }));
  }
  if (!geometry || typeof geometry !== 'object') return [];
  if (geometry.type === 'encoded_polyline') return decodeGooglePolyline(geometry.value);
  if (geometry.type === 'geojson_coordinates' && Array.isArray(geometry.value)) {
    return geometry.value
      .filter(point => Array.isArray(point) && Number.isFinite(Number(point[0])) && Number.isFinite(Number(point[1])) && Math.abs(Number(point[0])) <= 180 && Math.abs(Number(point[1])) <= 90)
      .map(([longitude, latitude]) => ({ latitude: Number(latitude), longitude: Number(longitude) }));
  }
  return [];
}
export async function getCurrentPickupAddress() {
  const permission = await Location.requestForegroundPermissionsAsync();
  if (!permission.granted) throw new Error('Pickup location के लिए Location permission दें।');
  const position = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
  const places = await Location.reverseGeocodeAsync({ latitude: position.coords.latitude, longitude: position.coords.longitude });
  const place = places?.[0];
  const address = formatAddress([place?.name || place?.street, place?.district || place?.subregion, place?.city, place?.region]);
  if (!address) throw new Error('आपकी GPS location मिली, लेकिन उसका address नहीं मिल पाया। Pickup manually लिखें।');
  return { address, latitude: position.coords.latitude, longitude: position.coords.longitude, accuracyMeters: position.coords.accuracy ?? null };
}
async function callGoogleMapsProxy(payload) {
  const { data, error } = await supabase.functions.invoke('google-maps-proxy', { body: payload });
  if(error||data?.error)throw await routeResponseError(error,data,payload.language||'hi');
  return data;
}
export async function getDrivingRoute(pickup, drop, coordinates = {}, language = 'hi', stops = [], options = {}) {
  if (!pickup?.trim() || !drop?.trim()) throw new Error('Pickup और Drop दोनों भरें।');
  const data = await callGoogleMapsProxy({
    action: 'route', pickup: pickup.trim(), drop: drop.trim(),
    pickup_latitude: coordinates.pickup_latitude ?? null, pickup_longitude: coordinates.pickup_longitude ?? null,
    drop_latitude: coordinates.drop_latitude ?? null, drop_longitude: coordinates.drop_longitude ?? null,
    pickup_place_id: coordinates.pickup_place_id ?? null, drop_place_id: coordinates.drop_place_id ?? null,
    stops: Array.isArray(stops) ? stops : [], language: language === 'en' ? 'en' : 'hi',
    resolve_pickup_area: options.resolvePickupArea === true
  });
  if (!data?.distanceKm || !['google_maps', 'openrouteservice'].includes(data.provider)) throw new Error('Google Maps / ORS से route distance नहीं मिली।');
  const routeOrigin = data.originPoint || data.origin || null;
  const routeDestination = data.destinationPoint || data.destination || null;
  const routeStops = Array.isArray(data.stops) && data.stops.length ? data.stops : (Array.isArray(stops) ? stops : []);
  return {
    ...data,
    durationMinutes: Number(data.durationMinutes || (String(data.durationText || '').match(/([0-9.]+)\s*min/i)?.[1]) || 0),
    routeGeometry: normalizeRouteGeometry(data.routeGeometry ?? data.geometry),
    originPoint: routeOrigin,
    destinationPoint: routeDestination,
    stops: routeStops,
    startAddress: pickup,
    endAddress: drop
  };
}
export async function searchGooglePlaces(input, language = 'hi') {
  const query = String(input || '').trim();
  if (query.length < 3) return [];
  // Use Google Places only. Device geocoder results are approximate and may
  // return a nearby locality instead of the address the customer entered.
  const data = await callGoogleMapsProxy({
    action: 'autocomplete',
    input: query,
    language: language === 'en' ? 'en' : 'hi',
    regionCode: 'IN'
  });
  const suggestions = Array.isArray(data?.suggestions) ? data.suggestions : [];
  const uttarakhandTerms = ['uttarakhand','dehradun','haridwar','tehri','tehri garhwal','pauri','pauri garhwal','uttarkashi','chamoli','rudraprayag','pithoragarh','almora','bageshwar','champawat','nainital','udham singh nagar','roorkee','rishikesh','haldwani','kashipur','ramnagar','mussoorie'];
  return suggestions.filter(item => {
    if (!item || !item.placeId || !(item.description || item.mainText)) return false;
    const text = `${item.description || ''} ${item.mainText || ''} ${item.secondaryText || ''}`.toLowerCase();
    return uttarakhandTerms.some(term => text.includes(term));
  });
}
export async function getGooglePlaceDetails(placeId) {
  if (!placeId) throw new Error('पहले स्थान चुनें।');
  if (String(placeId).startsWith('ors:')) {
    const [latitudeText, longitudeText] = String(placeId).slice(4).split(',');
    const latitude = Number(latitudeText);
    const longitude = Number(longitudeText);
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || Math.abs(latitude) > 90 || Math.abs(longitude) > 180) throw new Error('चुनी गई लोकेशन सही नहीं है।');
    const rows = await Location.reverseGeocodeAsync({ latitude, longitude });
    const place = rows?.[0];
    const address = formatAddress([place?.name || place?.street, place?.district || place?.subregion, place?.city, place?.region]);
    return { place_id: `ors:${latitude},${longitude}`, address, latitude, longitude };
  }
  return callGoogleMapsProxy({ action: 'details', place_id: placeId });
}
