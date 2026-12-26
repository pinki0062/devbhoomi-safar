import React,{useEffect,useMemo,useRef,useState} from 'react';
import {View,Text,ScrollView,Animated,Easing,StyleSheet} from 'react-native';
import {tickerGeometry,tickerMessages,TICKER_GAP} from './tickerGeometry.mjs';

// Horizontal ScrollView gives native text an unconstrained measure pass, unlike
// numberOfLines:1 in a constrained parent. Measure real glyph width, not length.
export default function ScrollingTicker({messages,fallback='',textStyle,reduceMotion=false,draft=false,testID}){
 const incoming=JSON.stringify(tickerMessages(messages,fallback));
 const latest=useRef(incoming),running=useRef(false);
 latest.current=incoming;
 const [active,setActive]=useState(incoming);
 const [viewport,setViewport]=useState(0);
 const [measurements,setMeasurements]=useState({key:'',widths:{},heights:{}});
 const animation=useRef(new Animated.Value(0)).current;
 const texts=useMemo(()=>JSON.parse(active),[active]);
 const activeRef=useRef(active);activeRef.current=active;
 useEffect(()=>{
  // Public feed refresh/rotation waits for current final glyph; draft preview
  // reacts immediately to deliberate edits. Unchanged refreshes never reset.
  if(draft||reduceMotion||!running.current)setActive(incoming);
 },[incoming,draft,reduceMotion]);
 const widths=measurements.key===active?texts.map((_,i)=>measurements.widths[i]||0):[];
 const geometry=tickerGeometry(widths,viewport);
 const period=geometry?.period||0,duration=geometry?.duration||0;
 const ready=!!geometry&&!reduceMotion;
 const measuredHeight=measurements.key===active?Math.max(0,...Object.values(measurements.heights)):0;
 const lineHeight=Math.max(32,Math.ceil(measuredHeight)+10);
 useEffect(()=>{
  if(!period||!duration||reduceMotion){running.current=false;return undefined;}
  let live=true,cycle=null;
  const next=()=>{
   if(!live)return;
   running.current=true;
   animation.setValue(0);
   cycle=Animated.timing(animation,{toValue:-period,duration,easing:Easing.linear,useNativeDriver:true,isInteraction:false});
   cycle.start(({finished})=>{
    if(!live||!finished)return;
    if(latest.current!==active){running.current=false;setActive(latest.current);return;}
    next();
   });
  };
  next();
  return()=>{live=false;running.current=false;cycle?.stop();};
 },[active,animation,period,duration,reduceMotion]);
 const capture=(i,event)=>{
  const {width,height}=event.nativeEvent.layout;
  if(activeRef.current!==active||!Number.isFinite(width)||width<=0)return;
  setMeasurements(old=>{
   const current=old.key===active?old:{key:active,widths:{},heights:{}};
   if(current.widths[i]===width&&current.heights[i]===height)return current;
   return {key:active,widths:{...current.widths,[i]:width},heights:{...current.heights,[i]:height}};
  });
 };
 const textProps={numberOfLines:1,ellipsizeMode:'clip',style:[s.text,textStyle]};
 return <View testID={testID} accessible={!reduceMotion} accessibilityRole="text" accessibilityLabel={texts.join(' · ')}
  onLayout={event=>{const width=event.nativeEvent.layout.width;if(width>0)setViewport(old=>Math.abs(old-width)>0.5?width:old);}}
  style={[s.viewport,{minHeight:lineHeight}]}>
  <ScrollView key={active} horizontal scrollEnabled={reduceMotion} showsHorizontalScrollIndicator={reduceMotion}
   removeClippedSubviews={false} keyboardShouldPersistTaps="handled" keyboardDismissMode="none"
   pointerEvents={reduceMotion?'auto':'none'} importantForAccessibility={ready?'no-hide-descendants':'auto'}
   style={[s.measure,{opacity:ready?0:1}]} contentContainerStyle={s.measureRow}>
   {texts.map((t,i)=><Text key={i} {...textProps} style={[s.text,textStyle,{marginRight:TICKER_GAP}]} onLayout={event=>capture(i,event)}>{t}</Text>)}
  </ScrollView>
  {ready?<Animated.View pointerEvents="none" importantForAccessibility="no-hide-descendants"
   style={[s.track,{width:geometry.period*geometry.copies,transform:[{translateX:animation}]}]}>
   {Array.from({length:geometry.copies},(_,copy)=><View key={copy} style={{flexDirection:'row',flexShrink:0,width:geometry.period,alignItems:'center'}}>
    {texts.map((t,i)=><View key={i} style={{width:geometry.items[i]+geometry.gap,flexShrink:0}}>
     <Text {...textProps} style={[s.text,textStyle,{width:geometry.items[i]}]}>{t}</Text>
    </View>)}
   </View>)}
  </Animated.View>:null}
 </View>;
}
const s=StyleSheet.create({
 viewport:{flex:1,minWidth:0,alignSelf:'stretch',overflow:'hidden',justifyContent:'center'},
 measure:{position:'absolute',left:0,right:0,top:0,bottom:0},
 measureRow:{flexDirection:'row',alignItems:'center'},
 text:{flexShrink:0,flexGrow:0,fontSize:14,lineHeight:21,fontWeight:'700',includeFontPadding:true},
 track:{position:'absolute',left:0,top:0,bottom:0,flexDirection:'row',alignItems:'center'},
});
