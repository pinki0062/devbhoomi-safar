import React, { useEffect, useRef, useState } from 'react';
import { Alert, AppState, Linking, Platform, StyleSheet, Text, TouchableOpacity, View, Vibration } from 'react-native';
import { createVideoPlayer } from 'expo-video';
import { createAdminAlarmOutput } from './adminAlarmOutput.mjs';
import {createSound} from './EmergencyButton';
import { supabase } from './supabase';
import { installNotificationPresentation } from './notificationPresentation.mjs';
import { createSosAlarmMonitor, SOS_ALARM_CHANNEL, SOS_ALARM_SOUND, ESCALATING_TEST_CHANNEL, ESCALATING_TEST_SOUND } from './sosAlarmCore.mjs';

async function prepareSound() {
  if (Platform.OS !== 'android' && Platform.OS !== 'ios') throw new Error('Use the dedicated desktop monitor');
  const n = await import('expo-notifications');
  if (Platform.OS==='android') {
    await n.setNotificationChannelAsync(SOS_ALARM_CHANNEL, {
      name:'D-SAFAR Emergency SOS',
      importance:n.AndroidImportance.HIGH,
      sound:SOS_ALARM_SOUND,
      vibrationPattern:[0,500,200,500],
      enableVibrate:true,
      lockscreenVisibility:n.AndroidNotificationVisibility.PRIVATE
    });
    // New channel avoids Android's immutable old sound setting; only a local
    // drill uses it until real push readiness is independently verified.
    await n.setNotificationChannelAsync(ESCALATING_TEST_CHANNEL,{
      name:'D-SAFAR Escalating SOS (test)',
      importance:n.AndroidImportance.HIGH,sound:ESCALATING_TEST_SOUND,
      vibrationPattern:[0,500,200,500],enableVibrate:true,
      lockscreenVisibility:n.AndroidNotificationVisibility.PRIVATE
    });
  }
  installNotificationPresentation(n);
  let permission=await n.getPermissionsAsync();
  if(!permission.granted)permission=await n.requestPermissionsAsync();
  if(!permission.granted)throw new Error('Notification permission required');
  if(Platform.OS==='android'){
    const channel=await n.getNotificationChannelAsync(ESCALATING_TEST_CHANNEL);
    if(!channel || channel.importance<n.AndroidImportance.HIGH || channel.sound===null)throw new Error('Emergency channel sound or importance is disabled');
  }
  return n;
}
function makeOutput(onError){
  let continuous=null;
  const testSound=createAdminAlarmOutput({maxMs:23000,createPlayer:()=>{
    if(!['android','ios'].includes(Platform.OS))throw Error('Mobile audio unavailable');
    const player=createVideoPlayer(require('../../assets/dsafar_siren_notification.wav'));
    try{
      player.volume=1;player.muted=false;player.loop=false;
      player.audioMixingMode='duckOthers';player.staysActiveInBackground=false;
      player.showNowPlayingNotification=false;return player;
    }catch(error){player.release();throw error;}
  }});
  const clearContinuous=()=>{
    const sound=continuous;continuous=null;
    if(sound){try{sound.stop();}catch(_){}try{sound.release();}catch(_){}}
  };
  return {
    async ring(){
      if(continuous)return; // native loop; monitor refresh does not restart the ramp.
      try{
        Vibration.vibrate(450);
        const sound=continuous=createSound(error=>{clearContinuous();onError(error);});
        await sound.play();
      }catch(error){clearContinuous();throw error;}
    },
    testRing:()=>testSound.ring(),
    clearTest:()=>testSound.clear(),
    clear(){testSound.clear();clearContinuous();Vibration.cancel();}
  };
}
const off={running:false,status:'off',open:null,lastSuccess:null,soundError:false};
export default function SosAlarmDuty({isSafetyPage,onOpenSafety,hintId,refreshKey,userId}) {
  const [armed,setArmed]=useState(false);
  const [testing,setTesting]=useState(false);
  const [backgroundTest,setBackgroundTest]=useState('idle');
  const backgroundTestRef=useRef({generation:0,id:null});
  const testRef=useRef({generation:0,busy:false});
  const [state,setState]=useState(off);
  const [foreground,setForeground]=useState(AppState.currentState==='active');
  const output=useRef(null);if(!output.current)output.current=makeOutput(()=>setState(old=>({...old,soundError:true})));
  const monitor=useRef(null);
  const alive=useRef(true);
  useEffect(()=>{alive.current=true;return()=>{alive.current=false;testRef.current.generation++;testRef.current.busy=false;output.current.clear();void cancelBackgroundTest(false);};},[]);
  useEffect(()=>{
    const sub=AppState.addEventListener('change',s=>{
      setForeground(s==='active');
      if(s!=='active'){testRef.current.generation++;testRef.current.busy=false;output.current.clearTest();if(alive.current)setTesting(false);}
      else void monitor.current?.refresh({hint:true});
    });
    return ()=>sub.remove();
  },[]);
  useEffect(()=>{
    if(!armed||!userId){setState(off);return undefined;}
    const m=createSosAlarmMonitor({
      fetchSummary:async({signal})=>{
        const {data,error}=await supabase.rpc('admin_get_sos_incident_summary').abortSignal(signal);
        if(error)throw error;
        return data;
      },
      ring:()=>output.current.ring(),
      clearAlarm:()=>output.current.clear(),
      report:setState
    });
    monitor.current=m;m.start();
    return ()=>{monitor.current=null;m.stop();};
  },[armed,userId]);
  useEffect(()=>{if(hintId)void monitor.current?.refresh({hint:true});},[hintId]);
  useEffect(()=>{if(refreshKey)void monitor.current?.refresh();},[refreshKey]);
  useEffect(()=>{
    if(isSafetyPage)return;
    testRef.current.generation++;testRef.current.busy=false;
    setTesting(false);
    if(!armed)output.current.clear();
    void cancelBackgroundTest();
  },[isSafetyPage,armed]);
  async function testAndArm(){
    if(testRef.current.busy||armed||!foreground)return;
    const gen=++testRef.current.generation;
    testRef.current.busy=true;setTesting(true);
    const current=()=>alive.current&&testRef.current.generation===gen&&AppState.currentState==='active';
    const finish=()=>{if(current()){testRef.current.busy=false;setTesting(false);}};
    try{
      // Direct foreground playback does not depend on a notification channel.
      await output.current.testRing();
      if(!current())return;
      Alert.alert('Emergency Sound Test','क्या अलग Emergency Beep सुनाई दी? यह केवल इस फोन का परीक्षण है, वास्तविक SOS नहीं।',[
        {text:'नहीं',style:'cancel',onPress:()=>{if(current()){setArmed(false);finish();}}},
        {text:'हाँ, ड्यूटी शुरू करें',onPress:()=>{if(current()){setArmed(true);finish();}}}
      ],{cancelable:false});
    }catch(e){
      if(current()){finish();Alert.alert('Emergency Sound तैयार नहीं','Media Volume और फोन के Speaker / Bluetooth की जाँच करें। Monitor को तैयार नहीं माना गया है।');}
    }
  }
  // An authorized Safety Center operator may schedule a single LOCAL sound
  // drill then lock the screen. No worker, push delivery or readiness enrollment.
  async function cancelBackgroundTest(update=true) {
    const state=backgroundTestRef.current;state.generation++;
    const id=state.id;state.id=null;
    if (id) {
      const n=await import('expo-notifications');
      await n.cancelScheduledNotificationAsync(id).catch(()=>{});
      await n.dismissNotificationAsync(id).catch(()=>{});
    }
    if(update && alive.current)setBackgroundTest('idle');
  }
  async function scheduleBackgroundTest() {
    if (Platform.OS!=='android' || backgroundTestRef.current.id || state.open>0) return;
    const gen=++backgroundTestRef.current.generation;
    setBackgroundTest('preparing');
    try {
      const n=await prepareSound();
      if(!alive.current || gen!==backgroundTestRef.current.generation)return;
      const id=await n.scheduleNotificationAsync({
        content:{ title:'D-SAFAR',body:'Emergency Sound Test — कोई वास्तविक SOS नहीं।',sound:ESCALATING_TEST_SOUND,data:{dsafarSosAlarm:true,soundTest:true,backgroundTest:true} },
        trigger:{type:n.SchedulableTriggerInputTypes.TIME_INTERVAL,seconds:15,repeats:false,channelId:ESCALATING_TEST_CHANNEL}
      });
      if(!alive.current || gen!==backgroundTestRef.current.generation){await n.cancelScheduledNotificationAsync(id).catch(()=>{});await n.dismissNotificationAsync(id).catch(()=>{});return;}
      backgroundTestRef.current.id=id;setBackgroundTest('scheduled');
    } catch (_) { if(alive.current&&gen===backgroundTestRef.current.generation)setBackgroundTest('failed'); }
  }
  const urgent=state.open>0;
  const issue=armed&&(state.status==='stale'||state.status==='denied'||state.soundError);
  if(!isSafetyPage&&!urgent&&!issue)return null;
  return <View style={[styles.card,urgent&&styles.urgent]}>
    <Text style={styles.heading}>{urgent?'🚨 SOS — स्वीकार करना बाकी':'SOS Emergency Monitoring'}</Text>
    {urgent?<Text style={styles.urgentText}>{state.open} SOS स्वीकार करना बाकी{state.status==='stale'?' · पिछली पुष्टि, कनेक्शन अस्थिर':''}</Text>:null}
    {urgent?<TouchableOpacity disabled={state.silenced} onPress={()=>monitor.current?.silenceLocal()} style={styles.secondary}><Text style={styles.secondaryText}>{state.silenced?'इस device की आवाज बंद · SOS अभी खुला है':'केवल इस device की आवाज बंद करें (SOS खुला रहेगा)'}</Text></TouchableOpacity>:null}
    {issue?<Text style={styles.warning}>{state.status==='denied'?'Safety अनुमति उपलब्ध नहीं है।':state.soundError?'Emergency आवाज नहीं बज सकी। Sound settings जाँचें।':'Server से ताज़ा SOS स्थिति नहीं मिली। Backup monitor जाँचें।'}</Text>:null}
    {isSafetyPage?<><Text style={styles.sub}>{armed?(foreground?(state.status==='ready'?'Monitor चालू · Server स्थिति सत्यापित':'Monitor स्थिति जाँच रहा है'):'OS अनुमति पर alarm और monitor जारी रखने की कोशिश'):'ड्यूटी से पहले Emergency Sound Test करें।'}</Text>
      <Text style={styles.sub}>ड्यूटी के दौरान siren लगातार बजता है। Background/locked/closed-app delivery, battery, notification और DND की अनुमति का वास्तविक परीक्षण अलग जरूरी है।</Text>
      {Platform.OS==='android'?<View>
        <Text style={styles.sub}>Background Sound Test केवल इस फोन में एक स्थानीय test notification भेजता है। वास्तविक Push बंद है।</Text>
        {backgroundTest==='scheduled'?<><Text style={styles.sub}>फोन लॉक करें। स्थानीय notification लगभग 15 सेकंड बाद निर्धारित है; Android की battery/scheduling settings से देर हो सकती है। आवाज सुनने के बाद वापस आकर Test समाप्त करें। केवल schedule होना आवाज आने की पुष्टि नहीं है।</Text><TouchableOpacity onPress={()=>void cancelBackgroundTest()} style={styles.secondary}><Text style={styles.secondaryText}>Test समाप्त करें / Cancel Test</Text></TouchableOpacity></>:<TouchableOpacity disabled={backgroundTest==='preparing'||urgent} onPress={()=>void scheduleBackgroundTest()} style={styles.button}><Text style={styles.buttonText}>{backgroundTest==='preparing'?'Preparing…':'Background Emergency Sound Test'}</Text></TouchableOpacity>}
        {backgroundTest==='failed'?<Text style={styles.warning}>Test schedule नहीं हुआ। Notification permission और D-SAFAR Emergency SOS channel की Sound settings जाँचें।</Text>:null}
      </View>:null}
      <TouchableOpacity disabled={testing||armed||!foreground} onPress={testAndArm} style={styles.button}><Text style={styles.buttonText}>{testing?'Testing…':armed?'Emergency Sound Test पूरा · Duty चालू':'Emergency Sound Test / Start Duty'}</Text></TouchableOpacity>
      {testing?<TouchableOpacity style={styles.secondary} onPress={()=>{testRef.current.generation++;testRef.current.busy=false;output.current.clearTest();setTesting(false);}}><Text style={styles.secondaryText}>Sound Test बंद करें</Text></TouchableOpacity>:null}
      <Text style={styles.sub}>DND में केवल OS और आपके द्वारा अनुमति दिए गए notification exception लागू होंगे। ऐप फोन की volume या DND सीमा नहीं बदलता।</Text>
      <TouchableOpacity onPress={()=>Linking.openSettings().catch(()=>Alert.alert('Sound settings','फोन की Settings में D-SAFAR Notifications और Media Volume जाँचें।'))} style={styles.secondary}><Text style={styles.secondaryText}>फोन की Sound / Notification / DND exception Settings</Text></TouchableOpacity>
      {armed?<TouchableOpacity onPress={()=>Alert.alert('ड्यूटी समाप्त करें?','सुनिश्चित करें कि कोई दूसरा अधिकृत Monitor चालू है।',[{text:'रद्द करें',style:'cancel'},{text:'Stop Duty',onPress:()=>setArmed(false)}])} style={styles.secondary}><Text style={styles.secondaryText}>Stop Duty</Text></TouchableOpacity>:null}
    </>:null}
    {!isSafetyPage?<TouchableOpacity onPress={onOpenSafety} style={styles.button}><Text style={styles.buttonText}>Safety Center खोलें</Text></TouchableOpacity>:null}
  </View>;
}
const styles=StyleSheet.create({
  card:{backgroundColor:'#FFF8EE',borderColor:'#E8A45D',borderWidth:1,borderRadius:10,padding:12,margin:8},
  urgent:{backgroundColor:'#FEECE9',borderColor:'#B3261E',borderWidth:2},
  heading:{fontSize:16,fontWeight:'700',color:'#103B5C'},
  urgentText:{fontSize:14,fontWeight:'700',color:'#B3261E',marginTop:5},
  warning:{fontSize:13,fontWeight:'600',color:'#9A3412',marginTop:6},
  sub:{fontSize:12,color:'#334155',marginTop:6},
  button:{backgroundColor:'#B3261E',borderRadius:8,padding:12,marginTop:8,alignItems:'center'},
  buttonText:{color:'#FFF',fontWeight:'700'},secondary:{padding:10,alignItems:'center'},
  secondaryText:{color:'#475569',fontWeight:'600'}
});
