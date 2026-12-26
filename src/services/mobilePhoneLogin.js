import * as SecureStore from 'expo-secure-store';
import { supabase } from './supabase';
const secretPattern=/^[a-f0-9]{64}$/;
const phoneKey=phone=>'dsafar.mobile-login.'+phone.replace(/\D/g,'');
const messages={
  invalid_phone:['सही 10 अंकों का भारतीय मोबाइल नंबर लिखें।','Enter a valid 10-digit Indian mobile number.'],
  missed_call_unavailable:['मिस्ड कॉल सेवा अभी उपलब्ध नहीं है। कृपया बाद में कोशिश करें।','Missed-call verification is temporarily unavailable. Try again later.'],
  service_unavailable:['लॉगिन सेवा अभी उपलब्ध नहीं है। कृपया थोड़ी देर बाद कोशिश करें।','Login is temporarily unavailable. Try again later.'],
  rate_limited:['अभी नए सत्यापन की सीमा पूरी है। 15 मिनट बाद कोशिश करें।','Verification limit reached. Try again in 15 minutes.'],
  cooldown:['नया OTP बनाने से पहले 60 सेकंड रुकें।','Wait 60 seconds before requesting a new OTP.'],
  expired:['सत्यापन की समय सीमा समाप्त हो गई। नया सत्यापन शुरू करें।','Verification expired. Start a new verification.'],
  incorrect:['OTP सही नहीं है। दोबारा जाँचें।','Incorrect OTP. Try again.'],
  attempt_limit:['अधिकतम प्रयास पूरे हुए। नया OTP बनाएँ।','Attempt limit reached. Request a new OTP.'],
  provider_credits_unavailable:['मिस्ड कॉल सेवा अभी उपलब्ध नहीं है।','Missed-call verification is currently unavailable.'],
  missed_call_required:['इस फोन को फिर से मिस्ड कॉल द्वारा सत्यापित करना होगा। दोबारा बटन दबाएँ।','Verify this device again by missed call. Tap the button again.']
};
async function invoke(body,language='hi'){
  const {data,error}=await supabase.functions.invoke('mobile-phone-login',{body});
  let payload=data;
  if(error){try{payload=await error.context?.json();}catch{}}
  if(error||payload?.error){
    const code=payload?.error||'service_unavailable';
    const e=new Error((messages[code]||messages.service_unavailable)[language==='hi'?0:1]);e.code=code;throw e;
  }
  return payload;
}
export async function startMobilePhoneLogin(phone,language='hi',forceMissedCall=false){
  const credential=await SecureStore.getItemAsync(phoneKey(phone));
  if(credential&&secretPattern.test(credential)&&!forceMissedCall){
    try{return await invoke({action:'start_repeat',phone,deviceSecret:credential},language)}
    catch(e){if(e.code==='missed_call_required')await SecureStore.deleteItemAsync(phoneKey(phone));throw e;}
  }
  return invoke({action:'start_missed_call',phone},language);
}
export async function finishMobilePhoneLogin(phone,challenge,code,language='hi'){
  if(!challenge)throw new Error(messages.expired[language==='hi'?0:1]);
  let payload;
  if(challenge.method==='missed_call'){
    payload=await invoke({action:'finish_missed_call',phone,requestId:challenge.requestId,requestToken:challenge.requestToken},language);
    if(payload?.pending)return {pending:true};
  }else if(challenge.method==='app_generated'){
    const credential=await SecureStore.getItemAsync(phoneKey(phone));
    if(!credential||!secretPattern.test(credential))throw new Error(messages.missed_call_required[language==='hi'?0:1]);
    payload=await invoke({action:'finish_repeat',phone,challengeId:challenge.challengeId,deviceSecret:credential,code},language);
  }else throw new Error(messages.expired[language==='hi'?0:1]);
  if(payload?.auth?.type!=='magiclink'||typeof payload.auth.token_hash!=='string')throw new Error(messages.service_unavailable[language==='hi'?0:1]);
  const {data,error}=await supabase.auth.verifyOtp({token_hash:payload.auth.token_hash,type:'magiclink'});
  if(error||!data?.session?.access_token||!data?.user)throw new Error(messages.service_unavailable[language==='hi'?0:1]);
  if(payload.deviceSecret&&secretPattern.test(payload.deviceSecret)){
    try{await SecureStore.setItemAsync(phoneKey(phone),payload.deviceSecret,{keychainAccessible:SecureStore.WHEN_UNLOCKED_THIS_DEVICE_ONLY})}catch{
      // The verified session remains valid; the next logout requires missed-call enrolment again.
    }
  }
  return data;
}
