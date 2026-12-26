import React from 'react';
import {View,Text,Image,TouchableOpacity,StyleSheet} from 'react-native';
import {MaterialCommunityIcons} from '@expo/vector-icons';
import {premium} from './premiumTravelTheme';

export const vehicleArt=Object.freeze({
 scooter:require('../../assets/vehicles-premium/scooter.webp'),bike:require('../../assets/vehicles-premium/bike.webp'),
 auto:require('../../assets/vehicles-premium/auto.webp'),car:require('../../assets/vehicles-premium/car.webp'),
 max_bolero:require('../../assets/vehicles-premium/bolero.webp'),sedan:require('../../assets/vehicles-premium/sedan.webp'),
 seven_seater:require('../../assets/vehicles-premium/ertiga.webp'),suv_muv:require('../../assets/vehicles-premium/suv.webp'),
 innova_crysta:require('../../assets/vehicles-premium/suv.webp'),van:require('../../assets/vehicles-premium/van.webp'),
 sharing_car:require('../../assets/vehicles-premium/sharing_car.webp'),tempo_traveller:require('../../assets/vehicles-premium/tempo_traveller.webp'),
});
export function VehicleSelectionCard({value,title,lang,selected,onPress,columnWidth='48%'}){
 return <TouchableOpacity testID={`vehicle-card-${value}`} accessibilityRole="button" accessibilityState={{selected}} activeOpacity={0.85}
  onPress={onPress} style={[s.card,{width:columnWidth},selected&&s.selected]}>
  {selected?<View style={s.badge}><MaterialCommunityIcons name="check" size={16} color="#fff"/></View>:null}
  <Image source={vehicleArt[value]||vehicleArt.car} resizeMode="contain" style={s.art}/>
  <Text style={s.title}>{title}</Text>
  {value==='tempo_traveller'?<Text style={s.note}>{lang==='hi'?'समूह यात्रा के लिए':'For group travel'}</Text>:null}
 </TouchableOpacity>;
}
const s=StyleSheet.create({
 card:{width:'48%',minWidth:0,backgroundColor:premium.white,borderRadius:14,borderColor:premium.border,borderWidth:1,padding:10,alignItems:'center',justifyContent:'center',minHeight:124,elevation:1,shadowColor:premium.navy,shadowOpacity:0.06,shadowRadius:4,shadowOffset:{width:0,height:1}},
 wide:{width:'31.5%'},selected:{borderColor:premium.action,borderWidth:1.5},
 art:{width:'100%',aspectRatio:1.6,backgroundColor:'#fff'},title:{color:premium.navy,fontSize:15,fontWeight:'800',textAlign:'center',lineHeight:21},note:{color:premium.muted,fontSize:12,lineHeight:17,textAlign:'center',marginTop:3},
 badge:{position:'absolute',right:7,top:7,zIndex:1,backgroundColor:premium.action,borderRadius:12,width:24,height:24,alignItems:'center',justifyContent:'center'},
});
