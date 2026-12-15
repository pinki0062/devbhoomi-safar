import React, { useEffect, useState } from 'react';
import { View, Text, TextInput, ScrollView, TouchableOpacity, Image, Alert, ActivityIndicator, StyleSheet } from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import { supabase } from '../services/supabase';
import { getAdvertisementBookingPackages, uploadAdvertiserMedia, createAdvertisementCampaign, getMyAdvertisementCampaigns } from './service';
const money = value => '₹' + Number(value || 0).toFixed(2);
export default function AdvertisementBookingScreen({ onClose }) {
  const [format,setFormat]=useState('ticker'),[title,setTitle]=useState(''),[message,setMessage]=useState('');
  const [durationDays,setDurationDays]=useState(null),[asset,setAsset]=useState(null);
  const [packages,setPackages]=useState([]),[campaigns,setCampaigns]=useState([]),[busy,setBusy]=useState(false),[userId,setUserId]=useState(null);
  const available=packages.filter(p=>p.format===format);
  const selected=available.find(p=>Number(p.duration_days)===Number(durationDays))||available[0];
  const subtotal=Number(selected?.package_price||0),tax=subtotal*Number(selected?.gst_percent||0)/100,total=subtotal+tax;
  useEffect(()=>{let live=true;(async()=>{try{const [{data:auth},rates,mine]=await Promise.all([supabase.auth.getUser(),getAdvertisementBookingPackages(),getMyAdvertisementCampaigns()]);if(!live)return;setUserId(auth?.user?.id||null);setPackages(rates);setCampaigns(mine);}catch(e){if(live)Alert.alert('Advertisement',e.message);}})();return()=>{live=false;};},[]);
  useEffect(()=>{setDurationDays(null);},[format]);
  const chooseMedia=async()=>{const p=await ImagePicker.requestMediaLibraryPermissionsAsync();if(!p.granted){Alert.alert('Permission','Please allow photo and video access.');return;}const r=await ImagePicker.launchImageLibraryAsync({mediaTypes:['images','videos'],quality:0.85,allowsEditing:false,videoMaxDuration:60});if(!r.canceled&&r.assets?.[0])setAsset(r.assets[0]);};
  const submit=async()=>{
    if(!selected){Alert.alert('Not available','Admin has not enabled this duration yet.');return;}
    if(!userId){Alert.alert('Login required','Please log in first.');return;}
    if(!title.trim()||!message.trim()){Alert.alert('Required','Enter the ad title and text.');return;}
    if(format==='poster'&&!asset){Alert.alert('Media required','Choose a photo or video for the poster ad.');return;}
    setBusy(true);try{const media=format==='poster'?await uploadAdvertiserMedia(asset,userId):null;
      const created=await createAdvertisementCampaign({format,title,message,media,durationDays:selected.duration_days});
      setTitle('');setMessage('');setAsset(null);
      try { setCampaigns(await getMyAdvertisementCampaigns()); } catch (_) { setCampaigns(current=>[created,...current]); }
      const isFree=Number(created?.total_amount)===0;
      Alert.alert(isFree?'Free booking saved':'Booking saved',isFree?'₹0 payment (waived). This free campaign still requires Admin approval before it appears.':'Campaign saved. Payment must be verified and Admin must approve it before it appears.');
    }catch(e){Alert.alert('Could not submit',e.message);}finally{setBusy(false);}
  };
  return <ScrollView style={styles.page} contentContainerStyle={styles.content}>
    <View style={styles.header}><Text style={styles.heading}>Advertisement Booking</Text><TouchableOpacity onPress={onClose}><Text style={styles.close}>Close</Text></TouchableOpacity></View>
    <Text style={styles.note}>Admin fixes each duration's package price and GST. You only select the duration; tax and total are calculated automatically.</Text>
    <View style={styles.switchRow}>
      <TouchableOpacity style={[styles.choice,format==='ticker'&&styles.selected]} onPress={()=>setFormat('ticker')}><Text style={styles.choiceText}>Text ticker</Text><Text style={styles.sub}>Lower blue strip</Text></TouchableOpacity>
      <TouchableOpacity style={[styles.choice,format==='poster'&&styles.selected]} onPress={()=>setFormat('poster')}><Text style={styles.choiceText}>Poster / Video</Text><Text style={styles.sub}>Separate poster placement</Text></TouchableOpacity>
    </View>
    <Text style={styles.label}>Advertisement title</Text><TextInput value={title} onChangeText={setTitle} maxLength={100} style={styles.input} placeholder="Business or offer title"/>
    <Text style={styles.label}>Advertisement text</Text><TextInput value={message} onChangeText={setMessage} maxLength={2000} multiline style={[styles.input,styles.multiline]} placeholder="Write your offer and contact details"/>
    {format==='poster'&&<TouchableOpacity style={styles.upload} onPress={chooseMedia}><Text style={styles.uploadText}>{asset?'Change photo / video':'Choose photo or video'}</Text></TouchableOpacity>}
    {asset?.uri&&<View style={styles.preview}>{asset.type==='video'?<Text>Video selected: {asset.fileName||'video'}</Text>:<Image source={{uri:asset.uri}} style={styles.image}/>}</View>}
    <Text style={styles.label}>Choose advertisement duration</Text>
    <View style={styles.switchRow}>{available.map(p=><TouchableOpacity key={p.duration_days} style={[styles.day,Number(selected?.duration_days)===Number(p.duration_days)&&styles.selected]} onPress={()=>setDurationDays(p.duration_days)}><Text style={styles.choiceText}>{p.duration_days} day{p.duration_days===1?'':'s'}</Text><Text style={styles.sub}>{money(p.package_price)}</Text></TouchableOpacity>)}</View>
    {selected?<View style={styles.summary}><Text>Package price: {money(subtotal)}</Text><Text>GST ({Number(selected.gst_percent)}%): {money(tax)}</Text><Text style={styles.total}>Total payable: {money(total)}</Text>{total===0?<Text style={styles.free}>Free launch offer · ₹0 payment</Text>:null}</View>:<Text style={styles.note}>No duration package is active. Admin must add and activate package rates.</Text>}
    <TouchableOpacity disabled={busy||!selected} style={[styles.submit,(busy||!selected)&&styles.disabled]} onPress={submit}>{busy?<ActivityIndicator color="#fff"/>:<Text style={styles.submitText}>{total===0?'Book free advertisement':'Continue to payment'}</Text>}</TouchableOpacity>
    <Text style={styles.warning}>A ₹0 package needs no payment. Paid packages are not published until gateway payment is verified and Admin approves them. All campaigns need Admin approval.</Text>
    <Text style={styles.section}>My advertisement bookings</Text>
    {campaigns.map(c=><View key={c.id} style={styles.campaign}><Text style={styles.choiceText}>{c.title}</Text><Text>{c.format==='ticker'?'Text ticker':'Poster / Video'} · {c.duration_days} days · {money(c.total_amount)}</Text><Text>Payment: {c.payment_status==='waived'?'Free / no payment':c.payment_status} · Approval: {c.approval_status}</Text>{c.rejection_reason?<Text>{c.rejection_reason}</Text>:null}</View>)}
  </ScrollView>;
}
const styles=StyleSheet.create({page:{flex:1,backgroundColor:'#fff'},content:{padding:18,paddingBottom:40},header:{flexDirection:'row',justifyContent:'space-between',alignItems:'center'},heading:{fontSize:22,fontWeight:'800',color:'#102B43'},close:{color:'#147DB3',fontWeight:'700'},note:{color:'#5D6874',lineHeight:20,marginVertical:12},switchRow:{flexDirection:'row',gap:10,marginVertical:10,flexWrap:'wrap'},choice:{flex:1,borderWidth:1,borderColor:'#D7DEE7',borderRadius:12,padding:12},day:{minWidth:85,borderWidth:1,borderColor:'#D7DEE7',borderRadius:12,padding:12},selected:{borderColor:'#147DB3',backgroundColor:'#EFF8FD'},choiceText:{fontWeight:'700',color:'#102B43'},sub:{color:'#66717E',fontSize:12,marginTop:5},label:{fontWeight:'700',color:'#243746',marginTop:14,marginBottom:6},input:{borderWidth:1,borderColor:'#CBD5DF',borderRadius:10,padding:12,color:'#182A38'},multiline:{minHeight:100,textAlignVertical:'top'},upload:{padding:15,borderRadius:10,backgroundColor:'#EAF5FB',marginTop:14,alignItems:'center'},uploadText:{fontWeight:'700',color:'#126D9E'},preview:{marginTop:10},image:{width:'100%',height:180,resizeMode:'contain'},summary:{padding:14,backgroundColor:'#F4F7FA',borderRadius:12,marginTop:18,gap:7},total:{fontWeight:'800',fontSize:18,color:'#102B43'},free:{fontWeight:'800',color:'#16804A'},submit:{backgroundColor:'#147DB3',padding:16,borderRadius:12,alignItems:'center',marginTop:20},disabled:{opacity:0.5},submitText:{color:'#fff',fontWeight:'800'},warning:{color:'#9A4D00',backgroundColor:'#FFF5E8',padding:12,borderRadius:10,marginTop:12,lineHeight:19},section:{fontSize:18,fontWeight:'800',marginTop:25,color:'#102B43'},campaign:{padding:12,borderWidth:1,borderColor:'#E1E7ED',borderRadius:10,marginTop:10,gap:5}});
