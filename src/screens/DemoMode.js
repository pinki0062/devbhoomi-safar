import {ResponsiveText as Text} from '../ui/ResponsivePrimitives';
import {responsiveColumnWidth} from '../ui/responsiveGeometry.mjs';
import React, { useMemo, useState } from 'react';
import { View, TouchableOpacity, ScrollView, StyleSheet, Alert, useWindowDimensions } from 'react-native';

// Local-only fixtures. This screen intentionally makes no Supabase/Auth/Storage/network calls.
const vehicles = [
  { id:'DEMO-001', name:'Sedan / Hatchback', seats:4, plain:20, hill:22 },
  { id:'DEMO-002', name:'Max / Bolero', seats:9, plain:20, hill:22 },
  { id:'DEMO-003', name:'Ertiga / SUV-MUV', seats:7, plain:23, hill:25 },
  { id:'DEMO-004', name:'Innova Crysta', seats:7, plain:25, hill:27 },
  { id:'DEMO-005', name:'Tempo Traveller', seats:10, plain:30, hill:32 }
];
const demoDrivers = [
  { id:'DRIVER-01', name:'Demo Driver 1', vehicle:'Max / Bolero', reg:'DEMO-UK-0001' },
  { id:'DRIVER-02', name:'Demo Driver 2', vehicle:'Ertiga / SUV-MUV', reg:'DEMO-UK-0002' }
];
const hotels = [
  { id:'HOTEL-01', name:'Devbhoomi Demo Retreat', place:'Rishikesh', rooms:8, rate:1800 },
  { id:'HOTEL-02', name:'Himalayan Demo Stay', place:'Uttarkashi', rooms:6, rate:2200 }
];
const money = n => '₹' + Math.round(n).toLocaleString('en-IN');

export default function DemoMode({ onExit }) {
  const {width,fontScale}=useWindowDimensions();const statWidth=responsiveColumnWidth(width,fontScale,2);
  const [tab,setTab]=useState('customer');
  const [mode,setMode]=useState('Sharing');
  const [terrain,setTerrain]=useState('plain');
  const [vehicleId,setVehicleId]=useState('DEMO-002');
  const [distance,setDistance]=useState(100);
  const [seats,setSeats]=useState(1);
  const [from,setFrom]=useState('Dehradun');
  const [to,setTo]=useState('Rishikesh');
  const [driverOnline,setDriverOnline]=useState(false);
  const [driverApproved,setDriverApproved]=useState(true);
  const [rideStatus,setRideStatus]=useState('No active demo ride');
  const [bookings,setBookings]=useState([]);
  const [reservations,setReservations]=useState([]);
  const [sos,setSos]=useState([]);
  const [notice,setNotice]=useState('यह अलग Demo Mode है। सभी रिकॉर्ड केवल इसी स्क्रीन की local memory में रहते हैं।');
  const [selectedHotel,setSelectedHotel]=useState('HOTEL-01');
  const vehicle=vehicles.find(v=>v.id===vehicleId)||vehicles[1];
  const hotel=hotels.find(h=>h.id===selectedHotel)||hotels[0];
  const rate=terrain==='plain'?vehicle.plain:vehicle.hill;
  const rawFare=distance*rate;
  const fare=mode==='Sharing'?(rawFare/Math.max(1,vehicle.seats))*Math.min(seats,vehicle.seats):rawFare;
  const summary=useMemo(()=>({bookings:bookings.length,reservations:reservations.length,sos:sos.length}),[bookings,reservations,sos]);
  const say=(title,message)=>Alert.alert(title,message,[{text:'ठीक है'}]);
  const bookTaxi=()=>{
    const row={id:'DEMO-BOOK-'+(bookings.length+1),mode,from,to,vehicle:vehicle.name,distance,terrain,seats:mode==='Sharing'?seats:vehicle.seats,fare:Math.round(fare),status:'Demo Confirmed'};
    setBookings(old=>[row,...old]); setRideStatus('New demo request received');
    setNotice('Taxi booking केवल Demo में confirm हुई है। कोई Live booking नहीं बनी।');
    say('Demo Taxi Booking सफल',from+' → '+to+'\n'+mode+' · '+vehicle.name+'\nDemo Fare: '+money(fare)+'\nStatus: Demo Confirmed\n\nLive डेटा में कोई बदलाव नहीं हुआ।');
  };
  const bookHotel=()=>{
    const row={id:'DEMO-HOTEL-BOOK-'+(reservations.length+1),name:hotel.name,place:hotel.place,rate:hotel.rate,status:'Demo Confirmed'};
    setReservations(old=>[row,...old]); setNotice('Hotel reservation केवल Demo में सेव हुई।');
    say('Demo Hotel Reservation',hotel.name+' · '+money(hotel.rate)+' / night\nकेवल Demo रिकॉर्ड।');
  };
  const triggerSos=()=>{
    const row={id:'DEMO-SOS-'+(sos.length+1),time:new Date().toLocaleString(),status:'Demo Alert Created'};
    setSos(old=>[row,...old]); setNotice('Demo SOS बनाया गया — यह Admin Demo Log में ही रहेगा। कोई वास्तविक SOS, फोन कॉल या 112 कॉल नहीं हुई।');
    say('DEMO SOS', 'यह केवल स्थानीय परीक्षण अलर्ट है। किसी व्यक्ति या emergency service को संदेश नहीं भेजा गया।');
  };
  const Btn=({value,onPress,active,small=false})=><TouchableOpacity onPress={onPress} style={[s.tab,small&&s.smallTab,active&&s.active]}><Text style={[s.tabText,active&&{color:'#fff'}]}>{value}</Text></TouchableOpacity>;
  const Card=({children})=><View style={s.card}>{children}</View>;
  return <ScrollView contentContainerStyle={s.wrap}>
    <View style={s.banner}><Text style={s.kicker}>DEVBHOOMI SAFAR</Text><Text style={s.title}>Demo Testing Centre</Text><Text style={s.sub}>Local simulation only · Live backend से पूरी तरह अलग</Text></View>
    <View style={s.notice}><Text style={s.noticeText}>{notice}</Text></View>
    <View style={s.tabs}>
      <Btn value="Customer" active={tab==='customer'} onPress={()=>setTab('customer')}/>
      <Btn value="Driver" active={tab==='driver'} onPress={()=>setTab('driver')}/>
      <Btn value="Hotel Owner" active={tab==='hotel'} onPress={()=>setTab('hotel')}/>
      <Btn value="Admin" active={tab==='admin'} onPress={()=>setTab('admin')}/>
    </View>
    {tab==='customer'&&<>
      <Text style={s.heading}>Taxi Booking Simulation</Text>
      <Card>
        <Text style={s.label}>Booking प्रकार</Text><View style={s.options}><Btn small value="Local" active={mode==='Local'} onPress={()=>setMode('Local')}/><Btn small value="Outstation Personal" active={mode==='Outstation Personal'} onPress={()=>setMode('Outstation Personal')}/><Btn small value="Outstation Sharing" active={mode==='Sharing'} onPress={()=>setMode('Sharing')}/></View>
        <Text style={s.label}>Route (sample)</Text><Text style={s.value}>{from} → {to}</Text><View style={s.options}><Btn small value="Dehradun–Rishikesh" active={from==='Dehradun'} onPress={()=>{setFrom('Dehradun');setTo('Rishikesh')}}/><Btn small value="Uttarkashi–Dehradun" active={from==='Uttarkashi'} onPress={()=>{setFrom('Uttarkashi');setTo('Dehradun')}}/></View>
        <Text style={s.label}>Vehicle</Text><View style={s.options}>{vehicles.map(v=><Btn key={v.id} small value={v.name} active={vehicleId===v.id} onPress={()=>setVehicleId(v.id)}/>)}</View>
        <Text style={s.label}>Area type</Text><View style={s.options}><Btn small value="Plain" active={terrain==='plain'} onPress={()=>setTerrain('plain')}/><Btn small value="Hilly" active={terrain==='hill'} onPress={()=>setTerrain('hill')}/></View>
        <Text style={s.label}>Demo distance: {distance} km</Text><View style={s.options}><Btn small value="50 km" active={distance===50} onPress={()=>setDistance(50)}/><Btn small value="100 km" active={distance===100} onPress={()=>setDistance(100)}/><Btn small value="200 km" active={distance===200} onPress={()=>setDistance(200)}/></View>
        {mode==='Sharing'&&<><Text style={s.label}>आपकी सीटें</Text><View style={s.options}><Btn small value="1 Seat" active={seats===1} onPress={()=>setSeats(1)}/><Btn small value="2 Seats" active={seats===2} onPress={()=>setSeats(2)}/><Btn small value="3 Seats" active={seats===3} onPress={()=>setSeats(3)}/></View></>}
        <View style={s.fareBox}><Text style={s.fareTitle}>अनुमानित Demo Fare</Text><Text style={s.fare}>{money(fare)}</Text><Text style={s.meta}>{money(rate)} / km · {terrain==='plain'?'Plain':'Hilly'} · {mode==='Sharing'?'चुनी हुई सीटों का sample कुल किराया':'Personal / Local sample fare'}</Text><Text style={s.meta}>यह illustrative calculation है; live fare quote नहीं।</Text></View>
        <TouchableOpacity style={s.button} onPress={bookTaxi}><Text style={s.buttonText}>Demo Taxi Book करें</Text></TouchableOpacity>
      </Card>
      <Text style={s.heading}>Hotel Reservation Simulation</Text>
      <Card><View style={s.options}>{hotels.map(h=><Btn key={h.id} small value={h.name} active={selectedHotel===h.id} onPress={()=>setSelectedHotel(h.id)}/>)}</View><Text style={s.name}>{hotel.name}</Text><Text style={s.meta}>{hotel.place} · {hotel.rooms} demo rooms</Text><Text style={s.fare}>{money(hotel.rate)} / night</Text><TouchableOpacity style={s.button} onPress={bookHotel}><Text style={s.buttonText}>Demo Room Reserve करें</Text></TouchableOpacity></Card>
      <Text style={s.heading}>Emergency Safety Demo</Text><Card><Text style={s.meta}>यह बटन केवल Demo SOS log बनाता है। वास्तविक SOS या 112 कॉल नहीं करता।</Text><TouchableOpacity style={s.sosButton} onPress={triggerSos}><Text style={s.buttonText}>PANIC / SOS — DEMO ONLY</Text></TouchableOpacity></Card>
    </>}
    {tab==='driver'&&<>
      <Text style={s.heading}>Demo Driver Panel</Text><Card><Text style={s.name}>Demo Driver 1</Text><Text style={s.meta}>Sample vehicle: Max / Bolero · DEMO-UK-0001</Text><Text style={s.meta}>Documents: DL / RC / Insurance / PUC — SAMPLE ONLY</Text><Text style={s.status}>Admin approval: {driverApproved?'Approved (Demo)':'Pending (Demo)'}</Text><Text style={s.status}>Availability: {driverOnline?'Online (Demo)':'Offline (Demo)'}</Text><View style={s.options}><Btn small value="Go Online" active={driverOnline} onPress={()=>{if(driverApproved){setDriverOnline(true);setNotice('Driver Demo में Online हुआ।')}}}/><Btn small value="Go Offline" active={!driverOnline} onPress={()=>setDriverOnline(false)}/></View><TouchableOpacity style={s.button} onPress={()=>setDriverApproved(v=>!v)}><Text style={s.buttonText}>Toggle Demo Approval</Text></TouchableOpacity></Card>
      <Text style={s.heading}>Ride Workflow</Text><Card><Text style={s.meta}>Current Demo ride status: {rideStatus}</Text><View style={s.options}>{['Request Accepted','Driver Arrived','Ride Started','Ride Completed'].map(st=><Btn key={st} small value={st} active={rideStatus===st} onPress={()=>{setRideStatus(st);setNotice('Ride status केवल Demo में बदला: '+st)}}/>)}</View><TouchableOpacity style={s.outlineButton} onPress={()=>{setRideStatus('No active demo ride');setDriverOnline(false)}}><Text style={s.outlineText}>Reset Demo Ride</Text></TouchableOpacity></Card>
    </>}
    {tab==='hotel'&&<><Text style={s.heading}>Demo Hotel Owner Panel</Text>{hotels.map(h=><Card key={h.id}><Text style={s.name}>{h.name}</Text><Text style={s.meta}>{h.place} · {h.rooms} rooms</Text><Text style={s.fare}>{money(h.rate)} / night</Text><Text style={s.meta}>Owner verification and room inventory are sample-only.</Text></Card>)}</>}
    {tab==='admin'&&<>
      <Text style={s.heading}>Demo Admin Overview</Text><View style={s.stats}><View style={[s.stat,{width:statWidth}]}><Text style={s.count}>{vehicles.length}</Text><Text style={s.meta}>Demo Vehicles</Text></View><View style={[s.stat,{width:statWidth}]}><Text style={s.count}>{demoDrivers.length}</Text><Text style={s.meta}>Demo Drivers</Text></View><View style={[s.stat,{width:statWidth}]}><Text style={s.count}>{summary.bookings}</Text><Text style={s.meta}>Taxi Bookings</Text></View><View style={[s.stat,{width:statWidth}]}><Text style={s.count}>{summary.reservations}</Text><Text style={s.meta}>Hotel Reservations</Text></View><View style={[s.stat,{width:statWidth}]}><Text style={s.count}>{summary.sos}</Text><Text style={s.meta}>Demo SOS Logs</Text></View></View>
      <Text style={s.heading}>Taxi Booking Records</Text>{bookings.length?bookings.map(b=><Card key={b.id}><Text style={s.name}>{b.id} · {b.status}</Text><Text style={s.meta}>{b.from} → {b.to} · {b.mode}</Text><Text style={s.meta}>{b.vehicle} · {b.distance} km · {money(b.fare)}</Text></Card>):<Text style={s.meta}>अभी कोई Demo booking नहीं।</Text>}
      <Text style={s.heading}>SOS Safety Log</Text>{sos.length?sos.map(x=><Card key={x.id}><Text style={s.name}>{x.id}</Text><Text style={s.meta}>{x.time} · {x.status}</Text></Card>):<Text style={s.meta}>अभी कोई Demo SOS नहीं।</Text>}
      <Text style={s.heading}>Admin controls — Demo only</Text><Card><Text style={s.meta}>Driver approval, fare master, live dispatch, real-time GPS, insurer confirmation और push delivery यहाँ live नहीं हैं। इन्हें वास्तविक backend से जोड़ने का कोई प्रयास इस Demo में नहीं किया जाता।</Text></Card>
    </>}
    <TouchableOpacity style={s.exit} onPress={onExit}><Text style={s.exitText}>Demo से बाहर जाएँ</Text></TouchableOpacity>
  </ScrollView>;
}
const s=StyleSheet.create({
  wrap:{padding:16,paddingBottom:40,backgroundColor:'#F4F9FD'},
  banner:{backgroundColor:'#149BD7',borderBottomWidth:5,borderBottomColor:'#FF8A2A',borderRadius:18,padding:20,marginBottom:12},
  kicker:{color:'#EAF8FF',fontWeight:'900',letterSpacing:2},title:{color:'#fff',fontSize:25,fontWeight:'900',marginTop:6},sub:{color:'#fff',marginTop:5},
  notice:{backgroundColor:'#FFF1E4',borderRadius:10,padding:12,marginBottom:12},noticeText:{color:'#713B12',fontWeight:'700'},
  tabs:{flexDirection:'row',flexWrap:'wrap',gap:7,marginBottom:12},tab:{paddingVertical:9,paddingHorizontal:12,borderRadius:20,backgroundColor:'#E2EEF5'},smallTab:{paddingVertical:7,paddingHorizontal:10},active:{backgroundColor:'#103B5C'},tabText:{color:'#103B5C',fontWeight:'800',fontSize:12},
  heading:{fontSize:19,fontWeight:'900',color:'#103B5C',marginTop:12,marginBottom:9},card:{backgroundColor:'#fff',borderWidth:1,borderColor:'#D5E5EF',borderRadius:14,padding:14,marginBottom:10},
  name:{fontSize:16,fontWeight:'900',color:'#173B54'},meta:{fontSize:12,color:'#526B7B',marginTop:5},label:{fontSize:13,fontWeight:'900',color:'#173B54',marginTop:12},value:{fontSize:15,fontWeight:'800',color:'#173B54',marginTop:5},
  options:{flexDirection:'row',flexWrap:'wrap',gap:7,marginTop:8},fareBox:{backgroundColor:'#FFF5EB',borderRadius:10,padding:12,marginTop:14},fareTitle:{fontWeight:'800',color:'#713B12'},fare:{color:'#C65C13',fontWeight:'900',fontSize:19,marginTop:7},
  button:{backgroundColor:'#149BD7',padding:12,borderRadius:10,alignItems:'center',marginTop:12},buttonText:{color:'#fff',fontWeight:'900'},sosButton:{backgroundColor:'#C62828',padding:14,borderRadius:10,alignItems:'center',marginTop:12},
  status:{fontWeight:'800',color:'#176B48',marginTop:8},outlineButton:{borderWidth:1,borderColor:'#149BD7',padding:11,borderRadius:10,alignItems:'center',marginTop:12},outlineText:{color:'#126A98',fontWeight:'900'},
  stats:{flexDirection:'row',flexWrap:'wrap',gap:8},stat:{width:'47%',backgroundColor:'#fff',padding:14,borderRadius:12},count:{fontSize:25,fontWeight:'900',color:'#149BD7'},
  exit:{backgroundColor:'#103B5C',padding:14,borderRadius:12,alignItems:'center',marginTop:20},exitText:{color:'#fff',fontWeight:'900'}
});
