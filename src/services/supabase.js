// Devbhoomi Safar - Supabase client
// Approved staging project target for the current Admin testing build.
// NEVER use a service_role/secret key in the mobile app.
import 'react-native-get-random-values';
import 'react-native-url-polyfill/auto';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as SecureStore from 'expo-secure-store';
import {createSecureSessionStorage} from './secureSessionStorage.mjs';
import {makePhotoUploadKey} from './photoBinary.mjs';
import { createClient } from '@supabase/supabase-js';
import { fetch as expoFetch } from 'expo/fetch';
import { isNativeStorageUpload } from './storageBinary.mjs';

const SUPABASE_URL = 'https://skjrjqavyarvvqbuveyn.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_2p7QsWjwMQjRBa3r-yGNug_Y7SteWi3';

export const isSupabaseConfigured =
  !SUPABASE_URL.includes('YOUR_PROJECT_ID') &&
  !SUPABASE_PUBLISHABLE_KEY.includes('YOUR_SUPABASE_PUBLISHABLE_KEY');

const secureAuthStorage=createSecureSessionStorage({secure:SecureStore,legacy:AsyncStorage,randomGeneration:makePhotoUploadKey,options:{keychainAccessible:SecureStore.AFTER_FIRST_UNLOCK_THIS_DEVICE_ONLY}});
export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: { storage: secureAuthStorage, autoRefreshToken: true, persistSession: true, detectSessionInUrl: false },
  global: { fetch: (input, init) => {
    const url = typeof input === 'string' ? input : input?.url;
    // Native Expo networking preserves the raw ArrayBuffer and explicit MIME header.
    if (isNativeStorageUpload(url, SUPABASE_URL, init)) {
      // Supabase passes a Headers object; normalize it for Expo's native fetch.
      const headers = {}; new Headers(init.headers).forEach((value, key) => { headers[key] = value; });
      return expoFetch(input, { ...init, headers });
    }
    return fetch(input, init);
  } }
});

export async function requireUser() {
  const { data, error } = await supabase.auth.getUser();
  if (error) throw error;
  if (!data.user) throw new Error('पहले मोबाइल OTP से लॉगिन करें।');
  return data.user;
}
export async function sendPhoneOtp(phone) {
  const { error } = await supabase.auth.signInWithOtp({ phone });
  if (error) throw error;
}
export async function verifyPhoneOtp(phone, token) {
  const { data, error } = await supabase.auth.verifyOtp({ phone, token, type: 'sms' });
  if (error) throw error;
  return data.user;
}
export async function saveProfile(user, language = 'hi') {
  const { error } = await supabase.from('profiles').upsert({
    id: user.id, phone: user.phone || null, preferred_language: language
  }, { onConflict: 'id' });
  if (error) throw error;
}
