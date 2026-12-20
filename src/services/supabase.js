// Devbhoomi Safar - Supabase client
// Add your Project URL and publishable key. NEVER use a service_role/secret key here.
import 'react-native-get-random-values';
import 'react-native-url-polyfill/auto';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient } from '@supabase/supabase-js';

const IS_TESTING_BUILD = process.env.EXPO_PUBLIC_APP_ENV === 'testing';
const STAGING_SUPABASE_URL = 'https://skjrjqavyarvvqbuveyn.supabase.co';
const CONFIGURED_SUPABASE_URL = process.env.EXPO_PUBLIC_SUPABASE_URL || '';
const CONFIGURED_SUPABASE_PUBLISHABLE_KEY = process.env.EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY || '';

if (IS_TESTING_BUILD && CONFIGURED_SUPABASE_URL !== STAGING_SUPABASE_URL) {
  throw new Error('Testing APK must connect only to the isolated Free Staging Supabase project.');
}
if (IS_TESTING_BUILD && !CONFIGURED_SUPABASE_PUBLISHABLE_KEY) {
  throw new Error('Testing APK requires the Free Staging Supabase publishable key.');
}

const SUPABASE_URL = IS_TESTING_BUILD
  ? CONFIGURED_SUPABASE_URL
  : (CONFIGURED_SUPABASE_URL || 'https://azxlgjqxhncamdykdzjn.supabase.co');
const SUPABASE_PUBLISHABLE_KEY = IS_TESTING_BUILD
  ? CONFIGURED_SUPABASE_PUBLISHABLE_KEY
  : (CONFIGURED_SUPABASE_PUBLISHABLE_KEY || 'sb_publishable_9lgvEkzwMY2pAOdxEjxiEw_xNrTtR_n');

export const isSupabaseConfigured =
  !SUPABASE_URL.includes('YOUR_PROJECT_ID') &&
  !SUPABASE_PUBLISHABLE_KEY.includes('YOUR_SUPABASE_PUBLISHABLE_KEY');

export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: { storage: AsyncStorage, autoRefreshToken: true, persistSession: true, detectSessionInUrl: false }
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
