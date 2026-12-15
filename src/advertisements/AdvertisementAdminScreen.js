import React, { useCallback, useEffect, useState } from 'react';
import { View, Text, TextInput, ScrollView, TouchableOpacity, ActivityIndicator, Alert, StyleSheet } from 'react-native';
import { listAdvertisementCampaignsForAdmin, listAdvertisementPackageRatesForAdmin, saveAdvertisementPackageRateForAdmin, reviewAdvertisementCampaignForAdmin } from './adminService';

const money = n => '₹' + Number(n || 0).toFixed(2);
const Field = ({label,value,onChangeText,keyboardType='numeric'}) => <View style={styles.field}><Text style={styles.label}>{label}</Text><TextInput value={String(value)} onChangeText={onChangeText} keyboardType={keyboardType} style={styles.input}/></View>;

export default function AdvertisementAdminScreen({ onClose }) {
  const [format,setFormat]=useState('ticker');
  const [days,setDays]=useState('1');
  const [price,setPrice]=useState('0');
  const [gst,setGst]=useState('0');
  const [active,setActive]=useState(true);
  const [rates,setRates]=useState([]);
  const [campaigns,setCampaigns]=useState([]);
  const [busy,setBusy]=useState(false);
  const [loading,setLoading]=useState(true);
  const refresh=useCallback(async()=>{setLoading(true);try{const [r,c]=await Promise.all([listAdvertisementPackageRatesForAdmin(),listAdvertisementCampaignsForAdmin()]);setRates(r);setCampaigns(c);}catch(e){Alert.alert('Advertisement Admin',e.message);}finally{setLoading(false);}},[]);
  useEffect(()=>{refresh();},[refresh]);
  const chooseRate=r=>{setFormat(r.format);setDays(String(r.duration_days));setPrice(String(r.package_price));setGst(String(r.gst_percent));setActive(!!r.active);};
  const save=async()=>{setBusy(true);try{await saveAdvertisementPackageRateForAdmin({format,durationDays:days,packagePrice:price,gstPercent:gst,active});await refresh();Alert.alert('Saved','Admin package price and GST updated.');}catch(e){Alert.alert('Could not save',e.message);}finally{setBusy(false);}};
  const review=async(id,decision)=>{setBusy(true);try{await reviewAdvertisementCampaignForAdmin(id,decision);await refresh();Alert.alert('Updated',decision==='approved'?'Campaign approved and scheduled.':decision==='rejected'?'Campaign rejected.':'Campaign paused.');}catch(e){Alert.alert('Review failed',e.message);}finally{setBusy(false);}};
  const total=Number(price||0)*(1+Number(gst||0)/100);
  return <ScrollView style={styles.page} contentContainerStyle={styles.content}>
    <View style={styles.header}><Text style={styles.heading}>Advertisement Admin</Text><TouchableOpacity onPress={onClose}><Text style={styles.close}>Close</Text></TouchableOpacity></View>
    <Text style={styles.note}>ऊपर की Devbhoomi Safar ticker Admin के पास ही रहेगी। Partner text ticker नीचे वाली पट्टी में और poster अलग placement पर ही जाएगा।</Text>
    <Text style={styles.section}>Fixed package price & GST</Text>
    <View style={styles.tabs}>{['ticker','poster'].map(x=><TouchableOpacity key={x} onPress={()=>setFormat(x)} style={[styles.tab,format===x&&styles.selected]}><Text style={styles.tabText}>{x==='ticker'?'Partner ticker':'Poster / Video'}</Text></TouchableOpacity>)}</View>
    <Field label="Duration (days)" value={days} onChangeText={setDays}/>
    <Field label="Package price (₹) — 0 for free launch offer" value={price} onChangeText={setPrice}/>
    <Field label="GST (%)" value={gst} onChangeText={setGst}/>
    <TouchableOpacity onPress={()=>setActive(v=>!v)} style={styles.toggle}><Text style={styles.tabText}>Package active: {active?'Yes':'No'} (tap to change)</Text></TouchableOpacity>
    <View style={styles.summary}><Text>Package: {money(price)}</Text><Text>GST: {money(Number(price||0)*Number(gst||0)/100)}</Text><Text style={styles.total}>Total customer pays: {money(total)}</Text></View>
    <TouchableOpacity disabled={busy} onPress={save} style={styles.primary}>{busy?<ActivityIndicator color="#fff"/>:<Text style={styles.primaryText}>Save Admin Package</Text>}</TouchableOpacity>
    <Text style={styles.section}>Existing packages</Text>
    {rates.map(r=><TouchableOpacity key={r.id} onPress={()=>chooseRate(r)} style={styles.card}><Text style={styles.title}>{r.format} · {r.duration_days} day(s)</Text><Text>{money(r.package_price)} + GST {r.gst_percent}% · {r.active?'Active':'Off'}</Text></TouchableOpacity>)}
    <Text style={styles.section}>Advertiser campaign approvals</Text>
    {loading?<ActivityIndicator/>:campaigns.map(c=><View key={c.id} style={styles.card}><Text style={styles.title}>{c.title}</Text><Text>{c.format} · {c.duration_days} days · Total {money(c.total_amount)}</Text><Text>Payment: {c.payment_status} · Approval: {c.approval_status}</Text>{c.payment_status==='waived'?<Text style={styles.free}>Free launch offer · no payment</Text>:null}
      {c.approval_status==='pending'?<View style={styles.actions}><TouchableOpacity disabled={busy||!['paid','waived'].includes(c.payment_status)} onPress={()=>review(c.id,'approved')} style={[styles.small,(!['paid','waived'].includes(c.payment_status))&&styles.disabled]}><Text style={styles.primaryText}>Approve</Text></TouchableOpacity><TouchableOpacity disabled={busy} onPress={()=>review(c.id,'rejected')} style={[styles.small,styles.reject]}><Text style={styles.primaryText}>Reject</Text></TouchableOpacity></View>:null}
      {c.approval_status==='approved'?<TouchableOpacity disabled={busy} onPress={()=>review(c.id,'paused')} style={[styles.small,styles.reject]}><Text style={styles.primaryText}>Pause campaign</Text></TouchableOpacity>:null}
    </View>)}
    <Text style={styles.warning}>Paid campaign तब तक approve नहीं हो सकता जब तक verified payment status server पर दर्ज न हो। यह screen payment gateway/webhook का विकल्प नहीं है।</Text>
  </ScrollView>;
}
const styles=StyleSheet.create({page:{flex:1,backgroundColor:'#fff'},content:{padding:18,paddingBottom:40},header:{flexDirection:'row',justifyContent:'space-between',alignItems:'center'},heading:{fontSize:22,fontWeight:'800',color:'#102B43'},close:{color:'#147DB3',fontWeight:'700'},note:{color:'#586777',lineHeight:20,marginVertical:12},section:{fontSize:18,fontWeight:'800',color:'#102B43',marginTop:22,marginBottom:10},tabs:{flexDirection:'row',gap:8},tab:{flex:1,borderWidth:1,borderColor:'#D5DEE8',padding:12,borderRadius:10},selected:{backgroundColor:'#EAF5FB',borderColor:'#147DB3'},tabText:{fontWeight:'700',color:'#17354A'},field:{marginTop:12},label:{fontWeight:'700',color:'#33495A',marginBottom:5},input:{borderWidth:1,borderColor:'#CBD5DF',borderRadius:9,padding:11,color:'#102B43'},toggle:{padding:12,backgroundColor:'#F1F5F8',borderRadius:9,marginTop:12},summary:{padding:13,backgroundColor:'#F4F7FA',borderRadius:10,gap:5,marginTop:14},total:{fontWeight:'800',fontSize:17,color:'#102B43'},primary:{backgroundColor:'#147DB3',padding:15,borderRadius:10,alignItems:'center',marginTop:14},primaryText:{color:'#fff',fontWeight:'800'},card:{borderWidth:1,borderColor:'#E0E7EE',borderRadius:10,padding:12,marginTop:9,gap:5},title:{fontWeight:'800',color:'#102B43'},actions:{flexDirection:'row',gap:8,marginTop:8},small:{backgroundColor:'#16804A',padding:10,borderRadius:8,alignItems:'center',flex:1},reject:{backgroundColor:'#A9342B'},disabled:{opacity:.4},free:{color:'#16804A',fontWeight:'700'},warning:{marginTop:18,padding:12,backgroundColor:'#FFF5E8',color:'#89500A',borderRadius:9,lineHeight:19}});
