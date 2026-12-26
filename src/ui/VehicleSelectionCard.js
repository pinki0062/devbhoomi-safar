import React,{useState} from 'react';
import {View,Text,Image,TouchableOpacity,StyleSheet,useWindowDimensions} from 'react-native';
import {MaterialCommunityIcons} from '@expo/vector-icons';
import {premium} from './premiumTravelTheme';
import {vehicleGridGeometry,vehicleCardGeometry} from './vehicleSelectionGeometry.mjs';

// Illustrations describe categories, not a particular vehicle or permitted passenger capacity.
export const vehicleArt=Object.freeze({
 scooter:require('../../assets/vehicles-locked/scooter.webp'),bike:require('../../assets/vehicles-locked/bike.webp'),
 auto:require('../../assets/vehicles-locked/auto.webp'),car:require('../../assets/vehicles-locked/sedan.webp'),
 max_bolero:require('../../assets/vehicles-locked/bolero.webp'),sedan:require('../../assets/vehicles-locked/sedan.webp'),
 seven_seater:require('../../assets/vehicles-locked/ertiga.webp'),suv_muv:require('../../assets/vehicles-locked/suv.webp'),
 innova_crysta:require('../../assets/vehicles-locked/innova_crysta.webp'),van:require('../../assets/vehicles-locked/tempo_traveller.webp'),
 sharing_car:require('../../assets/vehicles-locked/sedan.webp'),tempo_traveller:require('../../assets/vehicles-locked/tempo_traveller.webp'),
});
// Approved nominal category captions are display-only; actual RC, route and inventory checks stay server-side.
const categoryCaption=Object.freeze({max_bolero:['9 सीटर','9 seater'],sedan:['4 सीटर','4 seater'],suv_muv:['7–8 सीटर','7–8 seater'],seven_seater:['7 सीटर','7 seater']});
export function VehicleSelectionCard({value,title,lang,selected,onPress,cardWidth,fontScale=1}){
 const fullWidth=value==='tempo_traveller';
 const {horizontal,artWidth,artHeight}=vehicleCardGeometry(cardWidth,fontScale,fullWidth);
 const note=fullWidth?(lang==='hi'?'समूह यात्रा के लिए':'For group travel'):categoryCaption[value]?.[lang==='hi'?0:1];
 return <TouchableOpacity testID={`vehicle-card-${value}`} accessibilityRole="button" accessibilityLabel={note?`${title}, ${note}`:title} accessibilityState={{selected}} activeOpacity={0.85}
  onPress={onPress} style={[s.card,{width:cardWidth,flexDirection:horizontal?'row':'column'},selected&&s.selected]}>
  <Image testID={`vehicle-art-${value}`} source={vehicleArt[value]||vehicleArt.car} resizeMode="contain" style={[s.art,{width:artWidth,height:artHeight}]} />
  <View style={[s.body,horizontal?s.bodyRow:s.bodyStack]}>
   <Text testID={`vehicle-title-${value}`} style={[s.title,!horizontal&&s.center]}>{title}</Text>
   {note?<View style={[s.noteRow,!horizontal&&s.centerRow]}><MaterialCommunityIcons name="account-group" size={17} color="#E87500"/><Text testID={`vehicle-note-${value}`} style={[s.note,!horizontal&&s.center]}>{note}</Text></View>:null}
   <View style={[s.arrow,!horizontal&&s.centerArrow]}><MaterialCommunityIcons name={selected?'check':'arrow-right'} size={23} color="#fff" /></View>
  </View>
 </TouchableOpacity>;
}
export function VehicleSelectionGrid({options,lang,selected,onSelect,heading,gridId}){
 const {fontScale}=useWindowDimensions();
 const [contentWidth,setContentWidth]=useState(0);
 const geometry=vehicleGridGeometry(contentWidth,fontScale);
 return <View style={s.wrapper}>
  <View style={s.heading}>
   <View style={s.headingIcon}><MaterialCommunityIcons name="taxi" size={23} color="#fff"/></View>
   <Text style={s.headingText}>{heading}</Text>
   <MaterialCommunityIcons name="image-filter-hdr" size={23} color="#E98A22" />
  </View>
  <View testID={gridId} onLayout={e=>{const width=Math.floor(e.nativeEvent.layout.width);setContentWidth(old=>old===width?old:width);}} style={s.grid}>
   {contentWidth>0?options.map(([value,hiTitle,enTitle])=><VehicleSelectionCard key={value} value={value} title={lang==='hi'?hiTitle:enTitle} lang={lang} selected={selected===value} onPress={()=>onSelect(value)} cardWidth={value==='tempo_traveller'?geometry.width:geometry.cellWidth} fontScale={fontScale}/>):null}
  </View>
 </View>;
}
const s=StyleSheet.create({
 wrapper:{width:'100%',minWidth:0,maxWidth:'100%',gap:8},
 heading:{minWidth:0,flexDirection:'row',alignItems:'center',gap:7,backgroundColor:'#E9F7FD',borderColor:'#A9DDF7',borderWidth:1,borderRadius:16,paddingHorizontal:9,paddingVertical:7},
 headingIcon:{width:36,height:36,borderRadius:18,alignItems:'center',justifyContent:'center',backgroundColor:'#E87500',flexShrink:0},
 headingText:{flex:1,minWidth:0,color:premium.navy,fontSize:17,fontWeight:'900'},
 grid:{width:'100%',minWidth:0,flexDirection:'row',flexWrap:'wrap',justifyContent:'space-between',alignItems:'stretch',gap:8},
 card:{minWidth:0,backgroundColor:'#F8FCFF',borderRadius:15,borderColor:'#55B9F0',borderWidth:1.5,padding:7,alignItems:'center',justifyContent:'center',gap:4,minHeight:96,elevation:2,shadowColor:premium.navy,shadowOpacity:0.08,shadowRadius:4,shadowOffset:{width:0,height:2}},
 selected:{borderColor:'#E87500',backgroundColor:'#FFF8EE'},
 art:{flexShrink:0},body:{minWidth:0,alignSelf:'stretch',justifyContent:'center',gap:4},
 bodyRow:{flex:1},bodyStack:{width:'100%',alignItems:'center'},
 title:{color:premium.navy,fontSize:14,fontWeight:'900',flexShrink:1},
 noteRow:{flexDirection:'row',alignItems:'center',gap:3,maxWidth:'100%'},
 note:{color:premium.navy,fontSize:12,fontWeight:'700',flexShrink:1,minWidth:0},
 center:{textAlign:'center'},centerRow:{justifyContent:'center'},centerArrow:{alignSelf:'center'},
 arrow:{alignSelf:'flex-end',backgroundColor:'#E87500',borderRadius:20,minWidth:40,minHeight:28,paddingHorizontal:7,alignItems:'center',justifyContent:'center'},
});
