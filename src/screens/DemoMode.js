import React, { useMemo, useState } from 'react';
import { View, Text, TouchableOpacity, ScrollView, StyleSheet, Alert } from 'react-native';

// Fully isolated local demo fixtures. No Supabase/Auth/Storage calls are made here.
const taxis = [
  { id:'DEMO-TAXI-001', name:'Mahindra Max / Bolero', type:'9 Seater', driver:'Demo Driver 1', reg:'DEMO-UK-0001', status:'Demo Approved', fare:'₹20/km plain · ₹22/km hilly' },
  { id:'DEMO-TAXI-002', name:'SUV', type:'7 Seater', driver:'Demo Driver 2', reg:'DEMO-UK-0002', status:'Demo Approved', fare:'₹23/km plain · ₹25/km hilly' }
];
const hotels = [
  { id:'DEMO-HOTEL-001', name:'Devbhoomi Demo Retreat', place:'Rishikesh', owner:'Demo Hotel Owner 1', rooms:8, rate:'₹1,800 / night' },
  { id:'DEMO-HOTEL-002', name:'Himalayan Demo Stay', place:'Uttarkashi', owner:'Demo Hotel Owner 2', rooms:6, rate:'₹2,200 / night' }
];
export default function DemoMode({ onExit }) {
  const [tab,setTab]=useState('customer');
  const [bookings,setBookings]=useState([]);
  const [reservations,setReservations]=useState([]);
  const [notice,setNotice]=useState('यह अलग Demo Mode है। यहाँ की बुकिंग Live ग्राहक/पार्टनर डेटा में नहीं जाती।');
  const summary=useMemo(()=>({bookings:bookings.length,reservations:reservations.length}),[bookings,reservations]);
  const action=(kind,item)=>{
    const row={id:'DEMO-'+Date.now(),item:item.name,kind,status:'Demo Confirmed'};
    if(kind==='Taxi Booking') setBookings(old=>[row,...old]);
    else setReservations(old=>[row,...old]);
    setNotice(kind+' सफल — केवल Demo रिकॉर्ड में सेव हुआ।');
    Alert.alert(
      kind==='Taxi Booking'?'Demo Taxi Booking सफल':'Demo Hotel Reservation सफल',
      item.name+'\\nStatus: Demo Confirmed\\n\\nयह केवल Demo रिकॉर्ड है। Live Booking या Live डेटा में कोई बदलाव नहीं हुआ।',
      [{text:'ठीक है'}]
    );
  };
  const Btn=({value,onPress,active})=><TouchableOpacity onPress={onPress} style={[s.tab,active&&s.active]}><Text style={[s.tabText,active&&{color:'#fff'}]}>{value}</Text></TouchableOpacity>;
  return <ScrollView contentContainerStyle={s.wrap}>
    <View style={s.banner}><Text style={s.kicker}>DEV BHOOMI SAFAR</Text><Text style={s.title}>Demo Testing Centre</Text><Text style={s.sub}>केवल परीक्षण · Live डेटा से अलग</Text></View>
    <View style={s.notice}><Text style={s.noticeText}>{notice}</Text></View>
    <View style={s.tabs}><Btn value="Customer" active={tab==='customer'} onPress={()=>setTab('customer')}/><Btn value="Driver" active={tab==='driver'} onPress={()=>setTab('driver')}/><Btn value="Hotel Owner" active={tab==='hotel'} onPress={()=>setTab('hotel')}/><Btn value="Admin" active={tab==='admin'} onPress={()=>setTab('admin')}/></View>
    {tab==='customer'&&<><Text style={s.heading}>Demo Taxi Booking</Text>{taxis.map(x=><View key={x.id} style={s.card}><Text style={s.name}>🚕 {x.name}</Text><Text style={s.meta}>{x.type} · {x.driver}</Text><Text style={s.meta}>{x.reg} · {x.status}</Text><Text style={s.fare}>{x.fare}</Text><TouchableOpacity style={s.button} onPress={()=>action('Taxi Booking',x)}><Text style={s.buttonText}>Demo Taxi Book करें</Text></TouchableOpacity></View>)}<Text style={s.heading}>Demo Hotel Reservation</Text>{hotels.map(x=><View key={x.id} style={s.card}><Text style={s.name}>🏨 {x.name}</Text><Text style={s.meta}>{x.place} · {x.rooms} rooms · {x.owner}</Text><Text style={s.fare}>{x.rate}</Text><TouchableOpacity style={s.button} onPress={()=>action('Hotel Reservation',x)}><Text style={s.buttonText}>Demo Room Reserve करें</Text></TouchableOpacity></View>)}</>}
    {tab==='driver'&&<><Text style={s.heading}>Demo Driver Accounts</Text>{taxis.map(x=><View key={x.id} style={s.card}><Text style={s.name}>{x.driver}</Text><Text style={s.meta}>{x.name} · {x.reg}</Text><Text style={s.fare}>Demo documents: DL / RC / Insurance / PUC — SAMPLE ONLY</Text><Text style={s.meta}>Demo status: Approved for local simulation only</Text></View>)}</>}
    {tab==='hotel'&&<><Text style={s.heading}>Demo Hotel Owner Accounts</Text>{hotels.map(x=><View key={x.id} style={s.card}><Text style={s.name}>{x.owner}</Text><Text style={s.meta}>{x.name} · {x.place}</Text><Text style={s.fare}>Demo documents: Registration / Identity — SAMPLE ONLY</Text><Text style={s.meta}>Rooms: {x.rooms} · {x.rate}</Text></View>)}</>}
    {tab==='admin'&&<><Text style={s.heading}>Demo Admin Overview</Text><View style={s.stats}><View style={s.stat}><Text style={s.count}>2</Text><Text style={s.meta}>Demo Taxis</Text></View><View style={s.stat}><Text style={s.count}>2</Text><Text style={s.meta}>Demo Hotels</Text></View><View style={s.stat}><Text style={s.count}>{summary.bookings}</Text><Text style={s.meta}>Bookings</Text></View><View style={s.stat}><Text style={s.count}>{summary.reservations}</Text><Text style={s.meta}>Reservations</Text></View></View><Text style={s.heading}>Taxi Booking Records</Text>{bookings.map(x=><Text key={x.id} style={s.record}>{x.item} · {x.status}</Text>)}<Text style={s.heading}>Hotel Reservation Records</Text>{reservations.map(x=><Text key={x.id} style={s.record}>{x.item} · {x.status}</Text>)}</>}
    <TouchableOpacity style={s.exit} onPress={onExit}><Text style={s.exitText}>Demo से बाहर जाएँ</Text></TouchableOpacity>
  </ScrollView>;
}
const s=StyleSheet.create({wrap:{padding:16,paddingBottom:40,backgroundColor:'#F4F9FD'},banner:{backgroundColor:'#149BD7',borderBottomWidth:5,borderBottomColor:'#FF8A2A',borderRadius:18,padding:20,marginBottom:12},kicker:{color:'#EAF8FF',fontWeight:'900',letterSpacing:2},title:{color:'#fff',fontSize:25,fontWeight:'900',marginTop:6},sub:{color:'#fff',marginTop:5},notice:{backgroundColor:'#FFF1E4',borderRadius:10,padding:12,marginBottom:12},noticeText:{color:'#713B12',fontWeight:'700'},tabs:{flexDirection:'row',flexWrap:'wrap',gap:7,marginBottom:12},tab:{paddingVertical:9,paddingHorizontal:12,borderRadius:20,backgroundColor:'#E2EEF5'},active:{backgroundColor:'#103B5C'},tabText:{color:'#103B5C',fontWeight:'800'},heading:{fontSize:19,fontWeight:'900',color:'#103B5C',marginTop:12,marginBottom:9},card:{backgroundColor:'#fff',borderWidth:1,borderColor:'#D5E5EF',borderRadius:14,padding:14,marginBottom:10},name:{fontSize:16,fontWeight:'900',color:'#173B54'},meta:{fontSize:12,color:'#526B7B',marginTop:5},fare:{color:'#C65C13',fontWeight:'800',marginTop:8},button:{backgroundColor:'#149BD7',padding:12,borderRadius:10,alignItems:'center',marginTop:10},buttonText:{color:'#fff',fontWeight:'900'},stats:{flexDirection:'row',flexWrap:'wrap',gap:8},stat:{width:'47%',backgroundColor:'#fff',padding:14,borderRadius:12},count:{fontSize:25,fontWeight:'900',color:'#149BD7'},record:{padding:10,backgroundColor:'#fff',borderRadius:8,marginBottom:6,color:'#173B54'},exit:{backgroundColor:'#103B5C',padding:14,borderRadius:12,alignItems:'center',marginTop:20},exitText:{color:'#fff',fontWeight:'900'}});
