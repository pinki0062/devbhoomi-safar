import React,{useEffect,useState} from 'react';
import {View,Text,TouchableOpacity,StyleSheet,Platform} from 'react-native';
import {Image as ExpoImage} from 'expo-image';
import {VideoView,useVideoPlayer} from 'expo-video';
import {MaterialCommunityIcons} from '@expo/vector-icons';
import {AD_FRAME_ASPECT_RATIO,adMediaFit} from './adMediaFit.mjs';
import ScrollingTicker from '../ui/ScrollingTicker';

const fill=StyleSheet.absoluteFillObject;
const thumbnailCache=new Map();
const CACHE_LIMIT=8;
function rememberThumbnail(uri,thumbnail){
 thumbnailCache.delete(uri);thumbnailCache.set(uri,thumbnail);
 while(thumbnailCache.size>CACHE_LIMIT)thumbnailCache.delete(thumbnailCache.keys().next().value);
}

// The only artwork frame used by public and Admin previews. Backgrounds are
// decoration, never a substitute for the complete, uncropped foreground.
export function AdvertisementFrame({children,testID='advertisement-media-frame'}){
 return <View testID={testID} style={s.frame}>{children}</View>;
}
function Background({source}){
 return <View pointerEvents="none" importantForAccessibility="no-hide-descendants" style={fill}>
  <View style={[fill,s.matte]}/>
  {source?<ExpoImage source={source} style={fill} contentFit="cover" blurRadius={24} autoplay={false} cachePolicy="memory-disk" accessible={false}/>:null}
 </View>;
}
export function AdvertisementImage({uri,onError}){
 const source={uri};
 return <AdvertisementFrame>
  <Background source={source}/>
  <ExpoImage testID="advertisement-foreground-image" source={source} style={fill} contentFit="contain" contentPosition="center" autoplay cachePolicy="memory-disk" onError={onError}/>
 </AdvertisementFrame>;
}

export function AdvertisementVideo({uri,muted,onToggleMute,emergencyActive,lang,autoPlay=true}){
 const initialThumb=thumbnailCache.get(uri)||null;
 const [dimensions,setDimensions]=useState(initialThumb?{width:initialThumb.width,height:initialThumb.height}:null);
 const [thumbnail,setThumbnail]=useState(initialThumb);
 const player=useVideoPlayer(uri,instance=>{
  instance.muted=muted;instance.loop=false;
  if(autoPlay)instance.play();
 });
 useEffect(()=>{player.muted=muted;},[player,muted]);
 useEffect(()=>{
  let live=true,requested=false;
  const useTrack=track=>{
   if(!live||!track?.size)return;
   const {width,height}=track.size;
   if(width>0&&height>0)setDimensions(old=>thumbnailCache.get(uri)?old:{width,height});
  };
  const prepare=()=>{
   if(!live||requested||Platform.OS==='web'||player.status!=='readyToPlay')return;
   requested=true;
   const cached=thumbnailCache.get(uri);
   if(cached){
    setThumbnail(cached);setDimensions({width:cached.width,height:cached.height});return;
   }
   // One small frame, not a second video player/download loop. Keep the native
   // thumbnail in a bounded in-memory cache across poster rotations.
   player.generateThumbnailsAsync(0,{maxWidth:320,maxHeight:180}).then(frames=>{
    if(!live||!frames?.[0])return;
    const frame=frames[0];rememberThumbnail(uri,frame);setThumbnail(frame);
    if(frame.width>0&&frame.height>0)setDimensions({width:frame.width,height:frame.height});
   }).catch(()=>{}); // neutral matte remains if the codec/remote source cannot yield a frame.
  };
  const trackSub=player.addListener('videoTrackChange',event=>{useTrack(event.videoTrack);prepare();});
  const loadSub=player.addListener('sourceLoad',event=>{useTrack(player.videoTrack||event.availableVideoTracks?.[0]);prepare();});
  const statusSub=player.addListener('statusChange',()=>{useTrack(player.videoTrack);prepare();});
  useTrack(player.videoTrack);prepare();
  return ()=>{live=false;trackSub.remove();loadSub.remove();statusSub.remove();};
 },[player,uri]);
 const fit=dimensions?adMediaFit(dimensions.width,dimensions.height):null;
 const rect=fit?{left:`${fit.leftPercent}%`,top:`${fit.topPercent}%`,width:`${fit.widthPercent}%`,height:`${fit.heightPercent}%`}:fill;
 return <View>
  <AdvertisementFrame>
   <Background source={thumbnail}/>
   <View style={[{position:'absolute'},rect]}>
    <VideoView testID="advertisement-foreground-video" player={player} style={{width:'100%',height:'100%'}} contentFit="contain" nativeControls allowsFullscreen allowsPictureInPicture={false}/>
   </View>
  </AdvertisementFrame>
  <View style={s.audioRow}>
   <TouchableOpacity testID="advertisement-audio-toggle" accessibilityRole="button"
    accessibilityLabel={muted?(lang==='hi'?'विज्ञापन की आवाज चालू करें':'Unmute advertisement'):(lang==='hi'?'विज्ञापन की आवाज बंद करें':'Mute advertisement')}
    accessibilityState={{selected:!muted,disabled:emergencyActive}} disabled={emergencyActive} onPress={onToggleMute}
    style={{width:48,height:48,alignItems:'center',justifyContent:'center',opacity:emergencyActive?0.5:1}}>
    <MaterialCommunityIcons name={muted?'volume-off':'volume-high'} size={25} color="#FFFFFF"/>
   </TouchableOpacity>
  </View>
 </View>;
}

// Admin selects a draft slide without changing the persisted files or rotation.
export function AdvertisementPreview({items,caption='',lang='hi',emergencyActive=false,collapsed=false,reduceMotion=false}){
 const [open,setOpen]=useState(!collapsed),[selected,setSelected]=useState(null),[muted,setMuted]=useState(true);
 if(!items?.length)return null;
 const item=items.find(entry=>entry.uri===selected)||items[0];
 const index=items.indexOf(item);
 const step=n=>setSelected(items[(index+n+items.length)%items.length].uri);
 return <View style={s.preview}>
  {collapsed?<TouchableOpacity accessibilityRole="button" onPress={()=>{setOpen(v=>!v);setMuted(true);}} style={s.previewButton}>
   <Text style={s.previewLabel}>{open?(lang==='hi'?'Preview बंद करें':'Close preview'):(lang==='hi'?'Customer preview देखें':'View customer preview')}</Text>
  </TouchableOpacity>:null}
  {open?<>
   <Text style={s.previewTitle}>{lang==='hi'?'Customer preview · 810 × 450':'Customer preview · 810 × 450'}</Text>
   {item.kind==='video'?<AdvertisementVideo key={item.uri} uri={item.uri} muted={muted||emergencyActive} emergencyActive={emergencyActive} onToggleMute={()=>setMuted(v=>!v)} lang={lang} autoPlay={!collapsed}/>:<AdvertisementImage key={item.uri} uri={item.uri}/>}
   {caption?<View style={s.caption}><ScrollingTicker testID="admin-poster-ticker-preview" messages={[caption]} textStyle={s.captionText} reduceMotion={reduceMotion} draft/></View>:null}
   {items.length>1?<View style={s.navigation}><TouchableOpacity accessibilityRole="button" accessibilityLabel="Previous advertisement preview" onPress={()=>step(-1)} style={s.previewButton}><Text style={s.previewLabel}>‹</Text></TouchableOpacity><Text>{index+1}/{items.length}</Text><TouchableOpacity accessibilityRole="button" accessibilityLabel="Next advertisement preview" onPress={()=>step(1)} style={s.previewButton}><Text style={s.previewLabel}>›</Text></TouchableOpacity></View>:null}
  </>:null}
 </View>;
}
const s=StyleSheet.create({
 frame:{width:'100%',aspectRatio:AD_FRAME_ASPECT_RATIO,overflow:'hidden',backgroundColor:'#D9E0E3',position:'relative'},
 matte:{backgroundColor:'#D9E0E3'},
 audioRow:{flexDirection:'row',justifyContent:'flex-end',backgroundColor:'#123B59',paddingHorizontal:8},
 preview:{marginVertical:8,borderRadius:10,overflow:'hidden',borderWidth:1,borderColor:'#DCE7EF'},
 previewTitle:{padding:8,color:'#112C43',fontWeight:'bold'},
 previewButton:{paddingHorizontal:12,paddingVertical:8,backgroundColor:'#EAF5FB',alignItems:'center'},
 previewLabel:{color:'#123B59',fontWeight:'bold'},
 navigation:{flexDirection:'row',justifyContent:'space-between',alignItems:'center',padding:6},
 caption:{minHeight:34,justifyContent:'center',backgroundColor:'#F36B12',paddingHorizontal:12},
 captionText:{color:'#FFFFFF',fontSize:14,fontWeight:'900'},
});
