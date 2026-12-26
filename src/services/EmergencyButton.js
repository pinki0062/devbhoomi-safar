import React, { useEffect, useRef, useState } from 'react';
import { Animated, Platform, StyleSheet, TouchableOpacity, View, Vibration } from 'react-native';
import { MaterialCommunityIcons } from '@expo/vector-icons';
import { createVideoPlayer } from 'expo-video';
import { createLocalEmergencyAlarm } from './localEmergencyAlarm.mjs';
import {createSirenRamp} from './sirenRamp.mjs';

// Use the bundled distinct peak-limited warning tone and 15 s gain ramp. This player never sends a push,
// calls a backend API, or changes the Owner/Operator alarm lifecycle.
export function createSound(onError) {
  if (!['android', 'ios'].includes(Platform.OS)) throw Error('Mobile audio unavailable');
  const player = createVideoPlayer(require('../../assets/dsafar_siren_steady.wav'));
  let listener;const ramp=createSirenRamp({setGain:gain=>{player.volume=gain;}});
  try {
    player.loop = true;
    player.muted = false;
    player.volume = 0.22;
    // Give the emergency sound priority over ordinary audio, without changing device volume.
    player.audioMixingMode = 'duckOthers';
    player.staysActiveInBackground = true;
    player.showNowPlayingNotification = Platform.OS === 'android';
    listener = player.addListener('statusChange', event => {
      if (event.status === 'error') onError(Error('Emergency sound playback error'));
    });
    return {
      play: () => {ramp.begin();return player.play();},
      stop: () => {ramp.stop();player.pause();},
      release: () => {ramp.stop();try { listener?.remove(); } finally { player.release(); } }
    };
  } catch (error) { ramp.stop();try { listener?.remove(); } finally { player.release(); } throw error; }
}
export function useLocalEmergencyAlarm({ role, userId, demo, lang }) {
  const [active, setActive] = useState(null);
  const [soundError, setSoundError] = useState(false);
  const controller = useRef(null);
  if (!controller.current) controller.current = createLocalEmergencyAlarm({
    createSound,
    onChange: key => { setActive(key); setSoundError(false); if (!key) Vibration.cancel(); },
    onError: () => { setSoundError(true); try { Vibration.vibrate([0, 350, 350, 350], true); } catch (_) {} }
  });
  useEffect(() => () => { controller.current.stop(); Vibration.cancel(); }, [userId, demo]);
  return { active, soundError, press: (key, activate) => controller.current.press(key, activate), stop: () => controller.current.stop() };
}
export default function EmergencyButton({ active, disabled = false, onPress, lang = 'hi' }) {
  const pulse = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    pulse.setValue(0);
    if (!active) return undefined;
    const animation = Animated.loop(Animated.sequence([
      Animated.timing(pulse, { toValue: 1, duration: 850, useNativeDriver: true }),
      Animated.timing(pulse, { toValue: 0, duration: 850, useNativeDriver: true })
    ]));
    animation.start();
    return () => animation.stop();
  }, [active, pulse]);
  return <TouchableOpacity testID="emergency-siren-button" accessibilityRole="button" accessibilityState={{ selected: active, disabled }}
      accessibilityLabel={active ? (lang === 'hi' ? 'केवल मोबाइल की आपातकालीन आवाज बंद करें' : 'Silence local emergency alarm') : (lang === 'hi' ? 'आपातकालीन सहायता और आवाज शुरू करें' : 'Start emergency assistance and alarm')}
      accessibilityHint={lang === 'hi' ? 'आवाज बंद करने से भेजा गया SOS रद्द नहीं होगा' : 'Silencing does not cancel an existing SOS'}
      disabled={disabled} activeOpacity={0.85} onPress={onPress} style={[styles.touch, disabled && styles.disabled]}>
    <View pointerEvents="none" style={styles.glow}>
      {active && <Animated.View style={[styles.pulse, { opacity: pulse.interpolate({inputRange:[0,1],outputRange:[0.65,0.15]}), transform:[{scale:pulse.interpolate({inputRange:[0,1],outputRange:[1,1.22]})}] }]} />}
      <View style={styles.base}><View style={styles.face}>
        <View style={styles.highlight} />
        <MaterialCommunityIcons name="alarm-light" size={46} color="#FFFFFF" />
      </View></View>
    </View>
  </TouchableOpacity>;
}
const styles = StyleSheet.create({
  touch:{alignSelf:'center',alignItems:'center',justifyContent:'center',width:132,height:132,marginVertical:12},
  disabled:{opacity:0.4},
  glow:{width:120,height:120,borderRadius:60,backgroundColor:'#FFE8E8',alignItems:'center',justifyContent:'center'},
  pulse:{position:'absolute',width:108,height:108,borderRadius:54,backgroundColor:'#FF7777'},
  base:{width:98,height:102,borderRadius:51,backgroundColor:'#9C0610',paddingBottom:6,alignItems:'center',justifyContent:'flex-start',elevation:6},
  face:{width:98,height:96,borderRadius:49,borderWidth:2,borderColor:'#FF7777',backgroundColor:'#E51B23',alignItems:'center',justifyContent:'center',overflow:'hidden'},
  highlight:{position:'absolute',top:5,left:12,right:12,height:30,borderRadius:30,backgroundColor:'#F84D54',opacity:0.8}
});
