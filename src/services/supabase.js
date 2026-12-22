// Devbhoomi Safar - Supabase client
// Approved staging project target for the current Admin testing build.
// NEVER use a service_role/secret key in the mobile app.
import 'react-native-get-random-values';
import 'react-native-url-polyfill/auto';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = 'https://skjrjqavyarvvqbuveyn.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_2p7QsWjwMQjRBa3r-yGNug_Y7SteWi3';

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
