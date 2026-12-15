import React, { useEffect, useMemo, useState } from 'react';
import { View, Text, TextInput, ScrollView, TouchableOpacity, Image, Alert, ActivityIndicator, StyleSheet } from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import { supabase } from '../services/supabase';
import { getAdvertisementBookingPackages, uploadAdvertiserMedia, createAdvertisementCampaign, getMyAdvertisementCampaigns } from './service';

const money = value => '₹' + Number(value || 0).toFixed(2);
export default function AdvertisementBookingScreen({ onClose }) {
  const [format, setFormat] = useState('ticker');
  const [title, setTitle] = useState('');
  const [message, setMessage] = useState('');
  const [dailyBudget, setDailyBudget] = useState('100');
  const [durationDays, setDurationDays] = useState('3');
  const [asset, setAsset] = useState(null);
  const [mediaInfo, setMediaInfo] = useState(null);
  const [packages, setPackages] = useState([]);
  const [campaigns, setCampaigns] = useState([]);
  const [busy, setBusy] = useState(false);
  const [userId, setUserId] = useState(null);
  const pkg = packages.find(p => p.format === format);
  const subtotal = Math.max(0, Number(dailyBudget) || 0) * Math.max(0, Number(durationDays) || 0);
  const fee = subtotal * Number(pkg?.platform_fee_percent || 0) / 100;
  const tax = (subtotal + fee) * Number(pkg?.gst_percent || 0) / 100;
  const total = subtotal + fee + tax;

  useEffect(() => {
    let live = true;
    (async () => {
      try {
        const [{ data: auth }, prices, mine] = await Promise.all([
          supabase.auth.getUser(), getAdvertisementBookingPackages(), getMyAdvertisementCampaigns()
        ]);
        if (!live) return;
        setUserId(auth?.user?.id || null); setPackages(prices); setCampaigns(mine);
      } catch (e) { if (live) Alert.alert('Advertisement', e.message); }
    })();
    return () => { live = false; };
  }, []);
  useEffect(() => {
    if (!pkg) return;
    setDailyBudget(String(pkg.daily_min));
    setDurationDays(String(pkg.min_days));
  }, [format, packages.length]);

  const chooseMedia = async () => {
    const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!permission.granted) { Alert.alert('Permission', 'Please allow photo and video access.'); return; }
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images','videos'], quality: 0.85, allowsEditing: false, videoMaxDuration: 60
    });
    if (!result.canceled && result.assets?.[0]) setAsset(result.assets[0]);
  };
  const submit = async () => {
    if (!pkg) { Alert.alert('Not available', 'Admin has not activated this ad package yet.'); return; }
    if (!userId) { Alert.alert('Login required', 'Please log in first.'); return; }
    if (!title.trim() || !message.trim()) { Alert.alert('Required', 'Enter the ad title and text.'); return; }
    if (format === 'poster' && !asset) { Alert.alert('Media required', 'Choose a photo or video for the poster ad.'); return; }
    const daily = Number(dailyBudget), days = Number(durationDays);
    if (!Number.isFinite(daily) || daily < Number(pkg.daily_min) || daily > Number(pkg.daily_max) ||
        !Number.isInteger(days) || days < Number(pkg.min_days) || days > Number(pkg.max_days)) {
      Alert.alert('Invalid budget', 'Budget or duration is outside Admin limits.'); return;
    }
    setBusy(true);
    try {
      let uploaded = null;
      if (format === 'poster') uploaded = await uploadAdvertiserMedia(asset, userId);
      await createAdvertisementCampaign({ format, title, message, mediaPath: uploaded?.path, dailyBudget: daily, durationDays: days });
      setCampaigns(await getMyAdvertisementCampaigns());
      setTitle(''); setMessage(''); setAsset(null);
      Alert.alert('Saved for payment', 'Your campaign is saved as unpaid. It will NOT go live until the payment gateway confirms payment and Admin approves it.');
    } catch (e) { Alert.alert('Could not submit', e.message); }
    finally { setBusy(false); }
  };
  return <ScrollView style={styles.page} contentContainerStyle={styles.content}>
    <View style={styles.header}><Text style={styles.heading}>Advertisement Booking</Text><TouchableOpacity onPress={onClose}><Text style={styles.close}>Close</Text></TouchableOpacity></View>
    <Text style={styles.note}>Choose a partner text ticker or a photo/video poster. Final placement is controlled by Devbhoomi Safar Admin.</Text>
    <View style={styles.switchRow}>
      <TouchableOpacity style={[styles.choice,format==='ticker'&&styles.selected]} onPress={()=>setFormat('ticker')}><Text style={styles.choiceText}>Text ticker · lower blue strip</Text><Text style={styles.sub}>Text only · lower price</Text></TouchableOpacity>
      <TouchableOpacity style={[styles.choice,format==='poster'&&styles.selected]} onPress={()=>setFormat('poster')}><Text style={styles.choiceText}>Poster / Video</Text><Text style={styles.sub}>Media ad · higher price</Text></TouchableOpacity>
    </View>
    <Text style={styles.label}>Advertisement title</Text><TextInput value={title} onChangeText={setTitle} maxLength={100} style={styles.input} placeholder="Business or offer title"/>
    <Text style={styles.label}>Advertisement text</Text><TextInput value={message} onChangeText={setMessage} maxLength={2000} multiline style={[styles.input,styles.multiline]} placeholder="Write your offer and contact details"/>
    {format==='poster' && <TouchableOpacity style={styles.upload} onPress={chooseMedia}><Text style={styles.uploadText}>{asset ? 'Change photo / video' : 'Choose photo or video'}</Text></TouchableOpacity>}
    {asset?.uri && <View style={styles.preview}>{asset.type==='video'?<Text>Video selected: {asset.fileName || 'video'}</Text>:<Image source={{uri:asset.uri}} style={styles.image}/>}</View>}
    <Text style={styles.label}>Daily budget (₹)</Text><TextInput keyboardType="decimal-pad" value={dailyBudget} onChangeText={setDailyBudget} style={styles.input}/>
    <Text style={styles.label}>Duration (days)</Text><TextInput keyboardType="number-pad" value={durationDays} onChangeText={setDurationDays} style={styles.input}/>
    {pkg ? <View style={styles.summary}><Text>Ad budget: {money(subtotal)}</Text><Text>Platform fee: {money(fee)}</Text><Text>Estimated tax: {money(tax)}</Text><Text style={styles.total}>Estimated total: {money(total)}</Text><Text style={styles.sub}>Allowed daily budget: {money(pkg.daily_min)} – {money(pkg.daily_max)} · Duration: {pkg.min_days}–{pkg.max_days} days</Text></View> : <Text style={styles.note}>This package is not active yet. Admin must configure and enable its pricing.</Text>}
    <TouchableOpacity disabled={busy||!pkg} style={[styles.submit,(busy||!pkg)&&styles.disabled]} onPress={submit}>{busy?<ActivityIndicator color="#fff"/>:<Text style={styles.submitText}>Save campaign for payment</Text>}</TouchableOpacity>
    <Text style={styles.warning}>Payment gateway checkout and verified webhook are not connected in this isolated module yet. Saving a campaign does not mean payment is received. No ad will publish before verified payment and Admin approval.</Text>
    <Text style={styles.section}>My advertisement bookings</Text>
    {campaigns.map(c=><View key={c.id} style={styles.campaign}><Text style={styles.choiceText}>{c.title}</Text><Text>{c.format==='ticker'?'Text ticker':'Poster / Video'} · {money(c.total_amount)}</Text><Text>Payment: {c.payment_status} · Approval: {c.approval_status}</Text>{c.rejection_reason?<Text>{c.rejection_reason}</Text>:null}</View>)}
  </ScrollView>;
}
const styles=StyleSheet.create({
 page:{flex:1,backgroundColor:'#fff'},content:{padding:18,paddingBottom:40},header:{flexDirection:'row',justifyContent:'space-between',alignItems:'center'},
 heading:{fontSize:22,fontWeight:'800',color:'#102B43'},close:{color:'#147DB3',fontWeight:'700'},note:{color:'#5D6874',lineHeight:20,marginVertical:12},
 switchRow:{flexDirection:'row',gap:10,marginVertical:10},choice:{flex:1,borderWidth:1,borderColor:'#D7DEE7',borderRadius:12,padding:12},selected:{borderColor:'#147DB3',backgroundColor:'#EFF8FD'},
 choiceText:{fontWeight:'700',color:'#102B43'},sub:{color:'#66717E',fontSize:12,marginTop:5},label:{fontWeight:'700',color:'#243746',marginTop:14,marginBottom:6},
 input:{borderWidth:1,borderColor:'#CBD5DF',borderRadius:10,padding:12,color:'#182A38'},multiline:{minHeight:100,textAlignVertical:'top'},
 upload:{padding:15,borderRadius:10,backgroundColor:'#EAF5FB',marginTop:14,alignItems:'center'},uploadText:{fontWeight:'700',color:'#126D9E'},
 preview:{marginTop:10},image:{width:'100%',height:180,resizeMode:'contain'},summary:{padding:14,backgroundColor:'#F4F7FA',borderRadius:12,marginTop:18,gap:7},total:{fontWeight:'800',fontSize:18,color:'#102B43'},
 submit:{backgroundColor:'#147DB3',padding:16,borderRadius:12,alignItems:'center',marginTop:20},disabled:{opacity:0.5},submitText:{color:'#fff',fontWeight:'800'},
 warning:{color:'#9A4D00',backgroundColor:'#FFF5E8',padding:12,borderRadius:10,marginTop:12,lineHeight:19},section:{fontSize:18,fontWeight:'800',marginTop:25,color:'#102B43'},
 campaign:{padding:12,borderWidth:1,borderColor:'#E1E7ED',borderRadius:10,marginTop:10,gap:5}
});
