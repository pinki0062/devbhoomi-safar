#!/usr/bin/env python3
from pathlib import Path
import json
root = Path.cwd()

cfg = root / "app.config.js"
s = cfg.read_text()
anchor = "const androidMapsKey = process.env.GOOGLE_MAPS_ANDROID_API_KEY;"
if anchor not in s:
    raise SystemExit("app.config.js Maps-key anchor missing")
plugin_line = "config.expo.plugins = [...(config.expo.plugins || []), '@react-native-community/datetimepicker'];"
if plugin_line not in s:
    s = s.replace(anchor, plugin_line + "\n" + anchor, 1)
cfg.write_text(s)

backend = root / "src/services/backend.js"
s = backend.read_text()
old_sig = "export async function uploadMyDriverDocument({ uri, fileName, documentType }) {"
new_sig = "export async function uploadMyDriverDocument({ uri, fileName, documentType, ocrData = null }) {"
if s.count(old_sig) == 1:
    s = s.replace(old_sig, new_sig, 1)
    old = """  const saved = await supabase.from('driver_documents').insert({ driver_id:user.id, document_type:documentType, storage_path:path, review_status:'pending' }).select().single();
  if (saved.error) { await supabase.storage.from('driver-documents').remove([path]); throw saved.error; }
  return saved.data;
"""
    new = """  const saved = await supabase.from('driver_documents').insert({ driver_id:user.id, document_type:documentType, storage_path:path, review_status:'pending' }).select().single();
  if (saved.error) { await supabase.storage.from('driver-documents').remove([path]); throw saved.error; }
  const safeOcr = documentType === 'rc' && ocrData && !ocrData.error ? ocrData : null;
  if (safeOcr && String(safeOcr.rawText || '').trim()) {
    const metadata = await supabase.rpc('driver_save_rc_ocr_metadata', {
      p_document_id:saved.data.id,
      p_ocr_text:String(safeOcr.rawText || '').slice(0,20000),
      p_registration_number:safeOcr.registrationNumber || null,
      p_passenger_capacity:Number.isInteger(safeOcr.passengerCapacity) ? safeOcr.passengerCapacity : null
    });
    if (metadata.error) {
      await supabase.from('driver_documents').delete().eq('id', saved.data.id).eq('driver_id', user.id);
      await supabase.storage.from('driver-documents').remove([path]);
      throw metadata.error;
    }
  }
  return saved.data;
"""
    if s.count(old) != 1:
        raise SystemExit("uploadMyDriverDocument insert block mismatch")
    backend.write_text(s.replace(old, new, 1))
elif new_sig in s and "driver_save_rc_ocr_metadata" in s:
    print("Backend OCR RPC integration already applied.")
else:
    raise SystemExit("uploadMyDriverDocument signature mismatch")

migrations = root / "supabase/migrations"
migrations.mkdir(parents=True, exist_ok=True)
m1 = migrations / "20261209180000_driver_rc_ocr_metadata_v353.sql"
if not m1.exists():
    m1.write_text("""-- Persist on-device RC OCR suggestions for Admin review.
alter table public.driver_documents
  add column if not exists ocr_text text,
  add column if not exists ocr_registration_number text,
  add column if not exists ocr_passenger_capacity integer,
  add column if not exists ocr_engine text;

drop function if exists public.admin_list_pending_driver_documents();
create function public.admin_list_pending_driver_documents()
returns table(
  id uuid, driver_id uuid, document_type text, storage_path text,
  review_status text, created_at timestamptz,
  ocr_text text, ocr_registration_number text, ocr_passenger_capacity integer, ocr_engine text
)
language sql stable security definer
set search_path=public,private,pg_temp
as $$
  select d.id,d.driver_id,d.document_type,d.storage_path,d.review_status,d.created_at,
         d.ocr_text,d.ocr_registration_number,d.ocr_passenger_capacity,d.ocr_engine
  from public.driver_documents d
  where d.review_status='pending'
    and private.admin_has_permission('driver_verification')
  order by d.created_at asc;
$$;
revoke all on function public.admin_list_pending_driver_documents() from public,anon;
grant execute on function public.admin_list_pending_driver_documents() to authenticated;
""")
m2 = migrations / "20261209183000_driver_save_rc_ocr_metadata_v354.sql"
if not m2.exists():
    m2.write_text("""-- Driver may save only OCR suggestions for their own pending RC document.
create or replace function public.driver_save_rc_ocr_metadata(
  p_document_id uuid,
  p_ocr_text text,
  p_registration_number text,
  p_passenger_capacity integer
) returns void
language plpgsql security definer
set search_path=public,private,pg_temp
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_ocr_text is null or length(p_ocr_text) > 20000 then raise exception 'OCR text is missing or too long'; end if;
  if p_registration_number is not null and length(p_registration_number) > 20 then raise exception 'Invalid registration number'; end if;
  if p_passenger_capacity is not null and (p_passenger_capacity < 1 or p_passenger_capacity > 100) then raise exception 'Invalid passenger capacity'; end if;
  update public.driver_documents
     set ocr_text=p_ocr_text,
         ocr_registration_number=nullif(upper(regexp_replace(coalesce(p_registration_number,''),'[^A-Z0-9]','','g')),''),
         ocr_passenger_capacity=p_passenger_capacity,
         ocr_engine='google_mlkit_on_device',
         review_status='pending'
   where id=p_document_id and driver_id=v_user and document_type='rc';
  if not found then raise exception 'RC document not found or not owned by current driver'; end if;
end;
$$;
revoke all on function public.driver_save_rc_ocr_metadata(uuid,text,text,integer) from public,anon;
grant execute on function public.driver_save_rc_ocr_metadata(uuid,text,text,integer) to authenticated;
""")

app = root / "App.js"
s = app.read_text()
imp = "import * as ImagePicker from 'expo-image-picker';"
if s.count(imp) != 1:
    raise SystemExit("ImagePicker import anchor mismatch")
s = s.replace(imp, imp + "\nimport TextRecognition from '@react-native-ml-kit/text-recognition';\nimport { DateTimePickerAndroid } from '@react-native-community/datetimepicker';", 1)

helper_anchor = "const isValidHotelCalendarDate = (value) => {"
helper = r"""const openNativeDateTimePicker = (field, currentValue, isDate, update) => {
  const raw = String(currentValue || '');
  let initial = new Date();
  if (isDate) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(raw);
    if (m) initial = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12, 0, 0);
  } else {
    const m = /^(\d{1,2}):(\d{2})$/.exec(raw);
    if (m) initial = new Date(2000, 0, 1, Number(m[1]), Number(m[2]), 0);
  }
  const pad = n => String(n).padStart(2, '0');
  DateTimePickerAndroid.open({
    value: initial,
    mode: isDate ? 'date' : 'time',
    display: isDate ? 'calendar' : 'clock',
    is24Hour: true,
    onChange: (event, selected) => {
      if (event?.type !== 'set' || !selected) return;
      const next = isDate
        ? String(selected.getFullYear()) + '-' + pad(selected.getMonth() + 1) + '-' + pad(selected.getDate())
        : pad(selected.getHours()) + ':' + pad(selected.getMinutes());
      update(field, next);
    }
  });
};

const extractRcOcrFields = (rawText) => {
  const text = String(rawText || '').toUpperCase().replace(/[|]/g, 'I').replace(/\s+/g, ' ');
  const registration = text.match(/\b[A-Z]{2}\s*\d{1,2}\s*[A-Z]{1,3}\s*\d{1,4}\b/);
  const capacity = text.match(/(?:SEATING\s*CAPACITY|SITTING\s*CAPACITY|PASSENGER\s*CAPACITY|NO\.?\s*OF\s*SEATS|SEATS?)\s*[:\-]?\s*(\d{1,2})/i);
  const registrationNumber = registration ? registration[0].replace(/\s+/g, '') : null;
  const passengerCapacity = capacity ? Number(capacity[1]) : null;
  return {
    registrationNumber: registrationNumber && /^[A-Z]{2}\d{1,2}[A-Z]{1,3}\d{1,4}$/.test(registrationNumber) ? registrationNumber : null,
    passengerCapacity: Number.isInteger(passengerCapacity) && passengerCapacity >= 1 && passengerCapacity <= 20 ? passengerCapacity : null
  };
};

"""
if helper_anchor not in s:
    raise SystemExit("Date helper anchor missing")
if "const openNativeDateTimePicker =" not in s:
    s = s.replace(helper_anchor, helper + helper_anchor, 1)

old_date = "setCalendarMonth(new Date(d.getFullYear(),d.getMonth(),1)); setDateTimePicker(dateTimePicker === field ? null : field);"
if s.count(old_date) != 1:
    raise SystemExit("Date picker tap anchor mismatch")
s = s.replace(old_date, "setDateTimePicker(null); openNativeDateTimePicker(field, form[field], true, update);", 1)
old_time = "setDateTimePicker(dateTimePicker === field ? null : field);"
if s.count(old_time) != 1:
    raise SystemExit("Time picker tap anchor mismatch")
s = s.replace(old_time, "setDateTimePicker(null); openNativeDateTimePicker(field, form[field], false, update);", 1)

upload = "await uploadMyDriverDocument({uri:selectedDriverDocument.uri,fileName:selectedDriverDocument.name,documentType});"
if s.count(upload) != 1:
    raise SystemExit("RC document upload action anchor mismatch")
ocr_upload = """let ocrData = null;
          if (documentType === 'rc') {
            try {
              const recognized = await TextRecognition.recognize(selectedDriverDocument.uri);
              const rawText = String(recognized?.text || '').slice(0, 20000);
              ocrData = { rawText, ...extractRcOcrFields(rawText), engine: 'google_mlkit_on_device' };
            } catch (ocrError) {
              console.warn('On-device RC OCR failed; document will still be sent for manual Admin review.', ocrError);
            }
          }
          await uploadMyDriverDocument({uri:selectedDriverDocument.uri,fileName:selectedDriverDocument.name,documentType,ocrData});
          if (documentType === 'rc' && ocrData) {
            Alert.alert('RC OCR सुझाव', 'Registration: ' + (ocrData.registrationNumber || 'नहीं पढ़ा गया') + ' | Passenger Capacity: ' + (ocrData.passengerCapacity || 'नहीं पढ़ी गई') + ' | Admin अंतिम पुष्टि करेगा।');
          }"""
s = s.replace(upload, ocr_upload, 1)

import re
old_copy_pattern = r"RC फोटो Admin को भेजी जाएगी। OCR Native ML Kit dependency.*?अभी OCR उपलब्ध नहीं है।"
new_copy = "RC फोटो से Android पर Google ML Kit OCR Registration Number और Seating Capacity के सुझाव निकालेगा। OCR परिणाम केवल Admin review के लिए है; अंतिम RC verification Admin करेगा."
s, copy_count = re.subn(old_copy_pattern, new_copy, s, count=1)
if copy_count != 1:
    print("RC OCR copy pattern not found; check manually.")
admin_anchor = """        <Text style={styles.cardSub}>Pending · {item.created_at ? new Date(item.created_at).toLocaleString() : ''}</Text>
        <Button title="दस्तावेज़ 5 मिनट के लिए खोलें" """
admin_insert = """        <Text style={styles.cardSub}>Pending · {item.created_at ? new Date(item.created_at).toLocaleString() : ''}</Text>
        {item.document_type === 'rc' ? <View style={styles.record}>
          <Text style={styles.cardSub}>OCR सुझाव / OCR suggestions (Admin verification जरूरी)</Text>
          <Text style={styles.cardSub}>Registration Number: {item.ocr_registration_number || 'नहीं पढ़ा गया'}</Text>
          <Text style={styles.cardSub}>Passenger Capacity: {item.ocr_passenger_capacity || 'नहीं पढ़ी गई'}</Text>
          {item.ocr_engine ? <Text style={styles.cardSub}>Source: {item.ocr_engine}</Text> : null}
          {item.ocr_text ? <Text style={styles.cardSub}>OCR Text: {String(item.ocr_text).slice(0,800)}</Text> : null}
          <Text style={styles.cardSub}>अंतिम approval Admin मूल RC देखकर करेगा।</Text>
        </View> : null}
        <Button title="दस्तावेज़ 5 मिनट के लिए खोलें" """
if s.count(admin_anchor) != 1:
    raise SystemExit("Admin RC review UI anchor mismatch")
s = s.replace(admin_anchor, admin_insert, 1)
app.write_text(s)

app_json = root / "app.json"
data = json.loads(app_json.read_text())
if data.get("expo", {}).get("android", {}).get("package") != "com.devboomisafar.app":
    raise SystemExit("Unexpected Android package ID; refusing to change app identity")
data["expo"]["android"]["versionCode"] = 364
app_json.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")

for i, line in enumerate(s.splitlines()):
    if "getAdminPendingDriverDocuments" in line or "reviewAdminDriverDocument" in line:
        print("ADMIN_DOC_SOURCE", i + 1, line[:400])
        for j in range(max(0, i - 3), min(len(s.splitlines()), i + 7)):
            print(j + 1, s.splitlines()[j][:400])

print("v364 source patch applied: native DateTime picker, on-device RC OCR, owner-scoped metadata RPC, source migrations.")
