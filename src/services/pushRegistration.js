import AsyncStorage from '@react-native-async-storage/async-storage';
import { Platform } from 'react-native';
import { supabase } from './supabase';
import appConfig from '../../app.json';
import { createPushRegistration } from './pushRegistrationCore';
import { installNotificationPresentation } from './notificationPresentation.mjs';

// Native calls are bounded so unavailable FCM/Expo service cannot stall login/logout.
function bounded(work, ms = 8000) {
  let timer;
  return Promise.race([
    Promise.resolve().then(work),
    new Promise((_, reject) => { timer = setTimeout(() => reject(new Error('Push operation timed out')), ms); })
  ]).finally(() => clearTimeout(timer));
}
async function notifications() {
  return import('expo-notifications');
}
async function query(build) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 6000);
  try {
    const { error } = await build().abortSignal(controller.signal);
    if (error) throw error;
  } finally {
    clearTimeout(timer);
  }
}
export const pushRegistration = createPushRegistration({
  storage: AsyncStorage,
  platform: Platform.OS,
  projectId: appConfig.expo?.extra?.eas?.projectId,
  getUserId: async () => {
    const { data, error } = await bounded(() => supabase.auth.getSession());
    if (error) throw error;
    return data.session?.user?.id || null;
  },
  native: {
    prepare: () => bounded(async () => {
      const n = await notifications();
      installNotificationPresentation(n);
      if (Platform.OS === 'android') {
        await n.setNotificationChannelAsync('dsafar-updates', {
          name: 'D-SAFAR Notifications',
          importance: n.AndroidImportance.DEFAULT,
          sound:'default',
          lockscreenVisibility:n.AndroidNotificationVisibility.PRIVATE
        });
      }
    }),
    isGranted: () => bounded(async () => (await (await notifications()).getPermissionsAsync()).granted),
    // Permission dialogs are user-controlled; the lifecycle checks the current account after return.
    requestPermission: () => bounded(async () => (await (await notifications()).requestPermissionsAsync()).granted, 30000),
    getToken: projectId => bounded(async () => (await (await notifications()).getExpoPushTokenAsync({ projectId })).data)
  },
  registry: {
    upsert: (userId, token, platform) => query(() => supabase.from('device_push_tokens').upsert({
      user_id: userId, expo_push_token: token, platform, last_seen_at: new Date().toISOString()
    }, { onConflict: 'expo_push_token' })),
    remove: (userId, tokens) => query(() => supabase.from('device_push_tokens').delete()
      .eq('user_id', userId).in('expo_push_token', tokens))
  }
});
