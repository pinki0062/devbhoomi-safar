import React,{useEffect,useRef,useState} from 'react';
import {View,Text,Image,TouchableOpacity,StyleSheet,ActivityIndicator,Platform} from 'react-native';
import * as DocumentPicker from 'expo-document-picker';
import * as ImagePicker from 'expo-image-picker';
import {DriverFocusedInput as Input} from '../services/DriverFocusedInput';
import {DRIVER_DOCUMENT_LABELS,EXPIRY_DOCUMENT_TYPES} from '../services/driverDocumentRequirements.mjs';
import {REGISTRATION_DOCS,VEHICLE_CATEGORIES,initialDriverRegistration,latestRegistrationDocument,validateDriverRegistration} from '../services/partnerRegistration.mjs';
const categoryLabels=['Scooter','Bike','Auto','Max / Bolero','Sedan','SUV / MUV','7 Seater','Tempo Traveller'];
const documentHindi={identity:'Masked Aadhaar',license:'Driving Licence',live_photo:'Live Photo',rc:'Vehicle RC',pollution:'Pollution Certificate',insurance:'Insurance',fitness:'Fitness Certificate',permit:'Taxi / Commercial Permit'};
function Action({title,onPress,disabled=false,selected=false,testID}){return <TouchableOpacity accessibilityRole="button" accessibilityState={{disabled,selected}} testID={testID} onPress={onPress} disabled={disabled} style={[s.action,selected&&s.selected,disabled&&{opacity:.5}]}><Text style={[s.actionText,selected&&{color:'#143B57'}]}>{title}</Text></TouchableOpacity>}
export default function DriverRegistration({lang,load,submit,onComplete,pickExpiry}){
 const L=(hi,en)=>lang==='hi'?hi:en;
 const [snapshot,setSnapshot]=useState(null),[form,setForm]=useState({}),[documents,setDocuments]=useState({}),[busy,setBusy]=useState(false),[error,setError]=useState('');
 const locked=useRef(false),alive=useRef(true);
 const reload=async(prefill=true)=>{
   const next=await load();if(!alive.current)return;
   setSnapshot(next);if(prefill)setForm(initialDriverRegistration(next.profile,next.vehicles[0]));
 };
 useEffect(()=>{alive.current=true;reload().catch(e=>{if(alive.current)setError(e.message||'Registration unavailable')});return()=>{alive.current=false}},[]);
 const existing=snapshot?.vehicles?.[0]||null;
 const update=(key,value)=>setForm(old=>({...old,[key]:value}));
 const pick=async(type)=>{
   if(locked.current)return;
   setError('');
   try{
     let asset;
     if(type==='live_photo'){
       const permission=await ImagePicker.requestCameraPermissionsAsync();
       if(!permission.granted)throw new Error(L('Live Photo के लिए कैमरा अनुमति जरूरी है।','Camera permission is required for live photo.'));
       const shot=await ImagePicker.launchCameraAsync({mediaTypes:['images'],quality:.8});
       if(!shot.canceled)asset={...shot.assets[0],camera:true,name:'live-photo.jpg'};
     }else{
       const result=await DocumentPicker.getDocumentAsync({type:type==='rc'?['image/jpeg','image/png','image/webp']:['application/pdf','image/jpeg','image/png','image/webp'],copyToCacheDirectory:true,multiple:false});
       if(!result.canceled)asset=result.assets[0];
     }
     if(!asset?.uri)return;
     if((asset.size||asset.fileSize||0)>10*1024*1024)throw new Error(L('10 MB से छोटी फाइल चुनें।','Choose a file under 10 MB.'));
     setDocuments(old=>({...old,[type]:{...asset,expiresAt:old[type]?.expiresAt||''}}));
   }catch(e){setError(e.message);}
 };
 const save=async()=>{
   if(locked.current)return;
   locked.current=true;setBusy(true);setError('');
   try{
     validateDriverRegistration(form,documents,snapshot.documents,existing);
     const final=await submit({form,documents,lang,accountId:snapshot.accountId});
     if(alive.current)onComplete(final);
   }catch(e){
     if(alive.current){setError(e.message||L('पंजीकरण पूरा नहीं हुआ। दोबारा कोशिश करें।','Registration incomplete. Please retry.'));await reload(false).catch(()=>{});}
   }finally{locked.current=false;if(alive.current)setBusy(false);}
 };
 if(!snapshot)return <View style={s.card}>{error?<><Text style={s.error}>{error}</Text><Action title={L('दोबारा कोशिश करें','Retry')} onPress={()=>reload().catch(e=>setError(e.message))}/></>:<ActivityIndicator/>}</View>;
 const field=(key,label,placeholder,extra={})=><Input testID={'driver-reg-'+key} style={s.input} fieldTitle={label} value={form[key]||''} placeholder={placeholder} onChangeText={v=>update(key,v)} editable={!busy&&(!existing||key==='name'||key==='facilities')} {...extra}/>;
 return <View style={s.card}>
   <Text style={s.title}>{L('ड्राइवर पंजीकरण','Driver registration')}</Text>
   <Text style={s.note}>{L('Verified मोबाइल नंबर','Verified mobile number')}: {snapshot.phone}</Text>
   {field('name',L('पूरा नाम','Full name'),L('जैसे: अमन रावत','E.g. Aman Rawat'))}
   <Text style={s.heading}>{L('वाहन की जानकारी','Vehicle details')}</Text>
   {existing?<Text style={s.note}>{L('मौजूदा वाहन की जानकारी पहले से भरी है। अलग वाहन जोड़ने के लिए वाहन पैनल इस्तेमाल करें।','Your existing vehicle is prefilled. Use the vehicle panel for a different vehicle.')}</Text>:null}
   <View style={s.row}>{VEHICLE_CATEGORIES.map((v,i)=><Action key={v} title={categoryLabels[i]} selected={form.vehicle===v} disabled={busy||!!existing} onPress={()=>update('vehicle',v)}/>)}</View>
   {field('vehicle_company',L('कंपनी','Company'),'Maruti')}
   {field('vehicle_model',L('मॉडल','Model'),'Dzire')}
   {field('registration_number',L('वाहन नंबर','Registration number'),'UK07AB1234',{autoCapitalize:'characters'})}
   {field('seats',L('सीट संख्या','Seats'),'4',{keyboardType:'number-pad'})}
   <Text style={s.heading}>{L('ईंधन प्रकार','Fuel type')}</Text><View style={s.row}>{['petrol','diesel','electric'].map(v=><Action key={v} title={v} selected={form.fuel_type===v} disabled={busy||!!existing} onPress={()=>update('fuel_type',v)}/>)}</View>
   {field('facilities',L('सुविधाएँ','Facilities'),'AC, GPS',{editable:!busy&&!existing})}
   <Text style={s.heading}>{L('अनिवार्य दस्तावेज़','Required documents')}</Text>
   <Text style={s.note}>{L('Masked Aadhaar ही चुनें। पहले 8 अंक छिपे हों। Live Photo केवल कैमरे से लें। सभी दस्तावेज़ निजी Storage में रहेंगे।','Use masked Aadhaar, first eight digits hidden. Take a live photo with the camera. All documents stay in private storage.')}</Text>
   {REGISTRATION_DOCS.map(type=>{
     const existingDoc=latestRegistrationDocument(snapshot.documents,type,existing?.id);
     const doc=documents[type],label=lang==='hi'?documentHindi[type]:DRIVER_DOCUMENT_LABELS[type];
     return <View key={type} style={s.slot}>
       <Text style={s.heading}>{label}</Text>
       {existingDoc?<Text style={s.note}>{L('पहले जमा है','Already submitted')} · {existingDoc.review_status}</Text>:<>
         <Action testID={'driver-reg-doc-'+type} title={type==='live_photo'?L('कैमरा से फोटो लें','Take live photo'):doc?L('फाइल बदलें','Change file'):L('फाइल चुनें','Choose file')} disabled={busy} onPress={()=>pick(type)}/>
         {doc?.uri?<><Text style={s.note}>{L('फाइल चुनी गई','File selected')}</Text>{(type==='live_photo'||type==='rc'||String(doc.mimeType||'').startsWith('image/'))?<Image source={{uri:doc.uri}} style={s.preview} resizeMode="contain"/>:null}</>:null}
         {doc&&EXPIRY_DOCUMENT_TYPES.includes(type)?(Platform.OS==='android'?<Action disabled={busy} title={doc.expiresAt||L('समाप्ति तारीख चुनें','Choose expiry date')} onPress={()=>pickExpiry(type,doc.expiresAt,(_key,value)=>setDocuments(old=>({...old,[type]:{...old[type],expiresAt:value}}))).catch(e=>setError(e.message))}/>:<Input style={s.input} fieldTitle={L('समाप्ति तारीख','Expiry date')} placeholder='YYYY-MM-DD' value={doc.expiresAt} editable={!busy} onChangeText={value=>setDocuments(old=>({...old,[type]:{...old[type],expiresAt:value}}))}/>):null}
       </>}
     </View>;
   })}
   {error?<Text accessibilityLiveRegion="polite" style={s.error}>{error}</Text>:null}
   <Action testID="driver-reg-submit-all" disabled={busy} title={busy?L('जमा हो रहा है…','Submitting…'):L('सभी जानकारी जमा करें','Submit Registration')} onPress={save}/>
   <Text style={s.note}>{L('मंजूरी तक ड्राइवर ऑफलाइन रहेगा। अधूरी नेटवर्क प्रक्रिया फिर से जारी की जा सकती है।','Driver stays pending until verification. An interrupted submission can be resumed.')}</Text>
 </View>
}
const s=StyleSheet.create({card:{borderWidth:1,borderColor:'#DCE7EF',borderRadius:16,padding:14,backgroundColor:'#fff',gap:8},title:{fontSize:21,fontWeight:'900',color:'#103B5C'},heading:{fontSize:15,fontWeight:'800',color:'#103B5C',marginTop:7},note:{fontSize:13,color:'#52697B'},input:{borderWidth:1,borderColor:'#B8CCE0',borderRadius:10,minHeight:46,padding:10,color:'#17212B',backgroundColor:'#fff'},row:{flexDirection:'row',flexWrap:'wrap',gap:6},action:{padding:12,borderRadius:10,backgroundColor:'#126A9A',alignItems:'center'},selected:{backgroundColor:'#FFE8D0',borderWidth:1,borderColor:'#C57628'},actionText:{fontWeight:'700',color:'#fff'},slot:{padding:10,borderWidth:1,borderColor:'#DCE7EF',borderRadius:12,gap:8},preview:{width:'100%',height:100,backgroundColor:'#F2F7FB'},error:{color:'#B3261E',fontWeight:'700'}});
