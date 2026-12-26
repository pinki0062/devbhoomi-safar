import React,{useEffect,useRef,useState} from 'react';
import {View,Text,Image,TouchableOpacity,StyleSheet,ActivityIndicator} from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import * as DocumentPicker from 'expo-document-picker';
import {DriverFocusedInput as Input} from '../services/DriverFocusedInput';
import {roomTypeOptions,bedTypeOptions,ROOM_FACILITIES} from '../services/hotelRoomDetails.mjs';
import {HOTEL_CATEGORIES,HOTEL_REQUIRED_DOCS,hotelRegistrationForm,hotelRegistrationRoom,hotelPhotoRows,currentHotelDocument,unsavedHotelPhotos,uuidFromHex,validateHotelRegistration} from '../services/hotelRegistration.mjs';
import {makePhotoUploadKey} from '../services/photoBinary.mjs';
const newId=()=>uuidFromHex(makePhotoUploadKey());
function Action({title,onPress,disabled=false,selected=false,testID}){return <TouchableOpacity accessibilityRole="button" accessibilityState={{disabled,selected}} testID={testID} onPress={onPress} disabled={disabled} style={[s.action,selected&&s.selected,disabled&&{opacity:.5}]}><Text style={[s.actionText,selected&&{color:'#143B57'}]}>{title}</Text></TouchableOpacity>}
function DropDown({label,value,options,onChange,disabled,testID}) {
 const [open,setOpen]=useState(false),selected=options.find(o=>o[0]===value);
 return <View style={s.slot}><Text style={s.heading}>{label}</Text><Action testID={testID} title={(selected?.[1]||label)+' ▾'} onPress={()=>setOpen(v=>!v)} disabled={disabled}/>
  {open?options.map(([key,title,detail])=><TouchableOpacity key={key} accessibilityRole="button" accessibilityState={{selected:value===key}} style={s.option} disabled={disabled} onPress={()=>{onChange(key);setOpen(false)}}><Text style={s.heading}>{value===key?'✓ ':''}{title}</Text>{detail?<Text style={s.note}>{detail}</Text>:null}</TouchableOpacity>):null}</View>;
}
export default function HotelRegistration({lang,form,setForm,renderField,load,submit,onComplete}){
 const L=(hi,en)=>lang==='hi'?hi:en;
 const [snapshot,setSnapshot]=useState(null),[hotelId,setHotelId]=useState(newId),[rooms,setRooms]=useState([]),[documents,setDocuments]=useState({}),[propertyPhotos,setPropertyPhotos]=useState([]),[busy,setBusy]=useState(false),[error,setError]=useState('');
 const lock=useRef(false),alive=useRef(true);
 const init=(next,hotel)=>{
   const id=hotel?.id||newId();setHotelId(id);setForm(hotelRegistrationForm(next.profile,hotel));setDocuments({});setPropertyPhotos([]);
   const saved=(hotel?.hotel_rooms||[]).filter(r=>!r.archived_at).map(r=>hotelRegistrationRoom(id,r.id,r));
   setRooms(saved.length?saved:[hotelRegistrationRoom(id,newId())]);
 };
 const reload=async(prefill=true)=>{const next=await load();if(alive.current){setSnapshot(next);if(prefill)init(next,next.hotels.find(h=>h.approval_status==='pending'));}};
 useEffect(()=>{alive.current=true;reload().catch(e=>{if(alive.current)setError(e.message)});return()=>{alive.current=false}},[]);
 const patchRoom=(id,changes)=>setRooms(old=>old.map(r=>r.registration_room_id===id?{...r,...changes}:r));
 const update=(key,value)=>setForm(old=>({...old,[key]:value}));
 const chooseDoc=async(type)=>{
   if(lock.current)return;
   try{
     let file;
     if(type==='live_photo'){
       if(!(await ImagePicker.requestCameraPermissionsAsync()).granted)throw new Error(L('कैमरा अनुमति दें।','Camera permission is required.'));
       const result=await ImagePicker.launchCameraAsync({mediaTypes:['images'],quality:.8});if(!result.canceled)file={...result.assets[0],camera:true,name:'owner-live.jpg'};
     }else{
       const result=await DocumentPicker.getDocumentAsync({type:['application/pdf','image/jpeg','image/png','image/webp'],copyToCacheDirectory:true,multiple:false});
       if(!result.canceled)file=result.assets[0];
     }
     if(file?.uri){if((file.size||file.fileSize||0)>10*1024*1024)throw new Error('Maximum document size: 10 MB');setDocuments(old=>({...old,[type]:file}));}
   }catch(e){setError(e.message);}
 };
 const choosePhotos=async(roomId,camera=false)=>{
   if(lock.current)return;
   try{
     const room=rooms.find(r=>r.registration_room_id===roomId),files=room?room.room_photos:propertyPhotos;
     const existing=hotelPhotoRows(snapshot.images,hotelId,roomId).length;
     const remaining=room?3-existing-unsavedHotelPhotos(snapshot.images,hotelId,roomId,files).length:5-files.length;
     if(remaining<=0)return;
     const permission=camera?await ImagePicker.requestCameraPermissionsAsync():await ImagePicker.requestMediaLibraryPermissionsAsync();
     if(!permission.granted)throw new Error(L('फोटो अनुमति जरूरी है।','Photo permission is required.'));
     const result=await (camera?ImagePicker.launchCameraAsync({mediaTypes:['images'],quality:.9}):ImagePicker.launchImageLibraryAsync({mediaTypes:['images'],allowsMultipleSelection:true,selectionLimit:remaining,quality:.9}));
     if(!result.canceled){
       const picked=(result.assets||[]).slice(0,remaining).map(x=>({...x,uploadKey:makePhotoUploadKey()}));
       if(room)patchRoom(roomId,{room_photos:[...files,...picked]});else setPropertyPhotos(old=>[...old,...picked]);
     }
   }catch(e){setError(e.message);}
 };
 const save=async()=>{
   if(lock.current)return;lock.current=true;setBusy(true);setError('');
   const input={hotelId,form,rooms,documents,propertyPhotos,accountId:snapshot.accountId};
   try{validateHotelRegistration(input,snapshot);const final=await submit(input);if(alive.current)onComplete(final);}
   catch(e){if(alive.current){setError(e.message||'Registration incomplete');await reload(false).catch(()=>{});}}
   finally{lock.current=false;if(alive.current)setBusy(false);}
 };
 if(!snapshot)return <View style={s.card}>{error?<><Text style={s.error}>{error}</Text><Action title={L('दोबारा कोशिश करें','Retry')} onPress={()=>reload().catch(e=>setError(e.message))}/></>:<ActivityIndicator/>}</View>;
 const photos=(roomId,files,remove)=>{
   const saved=hotelPhotoRows(snapshot.images,hotelId,roomId),pending=unsavedHotelPhotos(snapshot.images,hotelId,roomId,files);
   return <View style={s.slot}><Text style={s.heading}>{roomId?L('कमरे की 3 फोटो','Three room photos'):L('होटल की फोटो','Property photos')} · {saved.length+pending.length}</Text>
     <View style={s.row}>{saved.map(r=><View key={r.id} style={s.thumb}>{r.image_url?<Image source={{uri:r.image_url}} style={s.image}/>:null}<Text style={s.note}>{r.approval_status}</Text></View>)}{pending.map(p=><View key={p.uploadKey} style={s.thumb}><Image source={{uri:p.uri}} style={s.image}/><Action title={L('हटाएँ','Remove')} disabled={busy} onPress={()=>remove(p.uploadKey)}/></View>)}</View>
     {(!roomId||saved.length+pending.length<3)?<View style={s.row}><Action title={L('Gallery से चुनें','Choose gallery photos')} disabled={busy} onPress={()=>choosePhotos(roomId)}/><Action title={L('कैमरा','Camera')} disabled={busy} onPress={()=>choosePhotos(roomId,true)}/></View>:null}
   </View>;
 };
 return <View style={s.card}>
 <Text style={s.title}>{L('होटल / होमस्टे पंजीकरण','Hotel / Homestay registration')}</Text>
 {snapshot.hotels.filter(h=>h.approval_status==='pending').length>1?<DropDown label={L('अधूरा पंजीकरण चुनें','Choose pending registration')} value={hotelId} options={snapshot.hotels.filter(h=>h.approval_status==='pending').map(h=>[h.id,h.name])} disabled={busy} onChange={id=>init(snapshot,snapshot.hotels.find(h=>h.id===id))}/>:null}
 <Text style={s.note}>{L('Verified मोबाइल','Verified mobile')}: {snapshot.phone}</Text>
 <View pointerEvents={busy?'none':'auto'}>
 <DropDown label={L('होटल श्रेणी चुनें','Choose property category')} value={form.hotel_category} options={HOTEL_CATEGORIES.map(c=>[c,c])} disabled={busy} onChange={v=>update('hotel_category',v)}/>
 {['name','owner_name','hotel_registration_number','address','hotel_facilities','message'].map(key=><React.Fragment key={key}>{renderField(key)}</React.Fragment>)}
 </View>
 <Text style={s.heading}>{L('मालिक के निजी दस्तावेज़','Private owner documents')}</Text>
 <Text style={s.note}>{L('Masked Aadhaar और कैमरे से Live Photo अनिवार्य हैं।','Masked Aadhaar and a camera live photo are required.')}</Text>
 {[...HOTEL_REQUIRED_DOCS,'hotel_registration'].map(type=>{
   const doc=currentHotelDocument(snapshot.documents,hotelId,type),selected=documents[type];return <View key={type} style={s.slot}>
   <Text style={s.heading}>{({aadhaar:'Masked Aadhaar',live_photo:'Live Photo',hotel_registration:L('Hotel Registration (यदि लागू)','Hotel Registration (if applicable)')})[type]}</Text>
   {doc?<Text style={s.note}>{L('पहले जमा है','Already submitted')} · {doc.review_status}</Text>:<><Action title={type==='live_photo'?L('Live Photo लें','Take live photo'):selected?L('फाइल बदलें','Change file'):L('दस्तावेज़ चुनें','Choose document')} disabled={busy} onPress={()=>chooseDoc(type)}/>{selected?.uri?<>{type==='live_photo'||String(selected.mimeType||'').startsWith('image/')?<Image source={{uri:selected.uri}} style={s.image}/>:<Text style={s.note}>{L('फाइल चुनी गई','File selected')}</Text>}</>:null}</>}
   </View>
 })}
 {photos(null,propertyPhotos,key=>setPropertyPhotos(old=>old.filter(x=>x.uploadKey!==key)))}
 <Text style={s.heading}>{L('कमरों की जानकारी','Room details')}</Text>
 {rooms.map((room,index)=>{
   const id=room.registration_room_id,patch=(key,value)=>patchRoom(id,{[key]:value});
   const fields=[['total_inventory',L('कुल कमरे','Total rooms'),'2'],['max_adults',L('अधिकतम वयस्क','Max adults'),'2'],['max_children',L('अधिकतम बच्चे','Max children'),'1'],['price_per_night',L('प्रति रात किराया','Price per night'),'1500'],['extra_bed_charge',L('Extra bed शुल्क','Extra bed charge'),'0']];
   const choices=[['air_conditioned',L('AC','Air conditioning')],['attached_bathroom',L('अटैच बाथरूम','Attached bathroom')],['hot_water',L('गर्म पानी','Hot water')],['gst_included',L('किराए में GST शामिल','GST included in rate')]];
   return <View key={id} style={s.slot}><Text style={s.heading}>{L('कमरा','Room')} {index+1}</Text>
     <DropDown testID={'hotel-reg-room-type-'+index} label={L('Room Type चुनें','Choose room type')} value={room.room_type} options={roomTypeOptions(lang)} disabled={busy} onChange={v=>patch('room_type',v)}/>
     <DropDown label={L('बेड प्रकार','Bed type')} value={room.bed_type} options={bedTypeOptions(lang)} disabled={busy} onChange={v=>patch('bed_type',v)}/>
     {fields.map(([key,label,placeholder])=><Input key={key} style={s.input} fieldTitle={label} keyboardType={key.includes('price')||key.includes('charge')?'decimal-pad':'number-pad'} value={String(room[key]??'')} placeholder={placeholder} editable={!busy} onChangeText={v=>patch(key,v)}/>)}
     {choices.map(([key,label])=><View key={key}><Text style={s.heading}>{label}</Text><View style={s.row}>{[true,false].map(v=><Action key={String(v)} title={v?L('हाँ','Yes'):L('नहीं','No')} selected={room[key]===v} disabled={busy} onPress={()=>patch(key,v)}/>)}</View></View>)}
     <Text style={s.heading}>{L('सुविधाएँ और भोजन','Facilities and meals')}</Text>
     <View style={s.row}>{ROOM_FACILITIES.map(f=><Action key={f} title={f} selected={room.room_facilities.includes(f)} disabled={busy} onPress={()=>patch('room_facilities',room.room_facilities.includes(f)?room.room_facilities.filter(x=>x!==f):[...room.room_facilities,f])}/>)}</View>
     {photos(id,room.room_photos,k=>patch('room_photos',room.room_photos.filter(x=>x.uploadKey!==k)))}
     {!room.room_id&&rooms.length>1?<Action title={L('इस draft कमरे को हटाएँ','Remove this draft room')} disabled={busy} onPress={()=>setRooms(old=>old.filter(r=>r.registration_room_id!==id))}/>:null}
   </View>
 })}
 <Action testID="hotel-reg-add-room" title={L('+ एक और कमरा जोड़ें','+ Add another room')} disabled={busy} onPress={()=>setRooms(old=>[...old,hotelRegistrationRoom(hotelId,newId())])}/>
 {error?<Text accessibilityLiveRegion="polite" style={s.error}>{error}</Text>:null}
 <Action testID="hotel-reg-submit-all" title={busy?L('जमा हो रहा है…','Submitting…'):L('सभी जानकारी जमा करें','Submit Registration')} disabled={busy} onPress={save}/>
 <Text style={s.note}>{L('जाँच पूरी होने पर ही होटल और कमरे ग्राहक को दिखेंगे।','Hotel and rooms are visible to customers only after verification.')}</Text>
 </View>;
}
const s=StyleSheet.create({card:{borderWidth:1,borderColor:'#DCE7EF',borderRadius:16,padding:14,backgroundColor:'#fff',gap:8},title:{fontSize:21,fontWeight:'900',color:'#103B5C'},heading:{fontSize:15,fontWeight:'800',color:'#103B5C',marginTop:5},note:{fontSize:13,color:'#52697B'},input:{borderWidth:1,borderColor:'#B8CCE0',borderRadius:10,minHeight:46,padding:10,color:'#17212B',backgroundColor:'#fff'},row:{flexDirection:'row',flexWrap:'wrap',gap:6},action:{padding:10,borderRadius:10,backgroundColor:'#126A9A',alignItems:'center'},selected:{backgroundColor:'#FFE8D0',borderWidth:1,borderColor:'#C57628'},actionText:{fontWeight:'700',color:'#fff'},slot:{padding:10,borderWidth:1,borderColor:'#DCE7EF',borderRadius:12,gap:8},option:{padding:8,borderWidth:1,borderColor:'#DCE7EF',borderRadius:8},thumb:{width:108,gap:3},image:{width:108,height:85,backgroundColor:'#F2F7FB',borderRadius:8},error:{color:'#B3261E',fontWeight:'700'}});
