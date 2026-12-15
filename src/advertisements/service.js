import { supabase } from '../services/supabase';
const fail = error => { if (error) throw new Error(error.message || 'Advertisement request failed'); };
export async function getAdvertisementBookingPackages() {
  const { data, error } = await supabase.from('advertisement_package_rates')
    .select('format,duration_days,package_price,gst_percent').eq('active', true)
    .order('duration_days', { ascending: true });
  fail(error); return data || [];
}
export async function uploadAdvertiserMedia(asset, userId) {
  if (!asset?.uri || !userId) throw new Error('Login and select a media file first.');
  const name = String(asset.fileName || asset.uri.split('/').pop() || 'ad-media').replace(/[^a-zA-Z0-9._-]/g, '_');
  const ext = (name.split('.').pop() || '').toLowerCase();
  const allowed = {jpg:['image/jpeg','image'],jpeg:['image/jpeg','image'],png:['image/png','image'],webp:['image/webp','image'],mp4:['video/mp4','video'],mov:['video/quicktime','video'],webm:['video/webm','video'],'3gp':['video/3gpp','video']};
  if (!allowed[ext]) throw new Error('Only JPG, PNG, WEBP, MP4, MOV, WEBM and 3GP files are supported.');
  if (asset.fileSize && asset.fileSize > 50*1024*1024) throw new Error('Maximum media size is 50 MB.');
  const [mime,mediaType]=allowed[ext]; const response=await fetch(asset.uri);
  if(!response.ok) throw new Error('Could not read selected media.');
  const blob=await response.blob();
  if(!blob.size || blob.size>50*1024*1024) throw new Error('Media is empty or exceeds 50 MB.');
  const path=`advertiser-campaigns/${userId}/${Date.now()}-${name}`;
  const {error}=await supabase.storage.from('advertisement-images').upload(path,blob,{contentType:mime,upsert:false});
  fail(error); return {path,mediaType,mimeType:mime,fileName:name,sizeBytes:blob.size};
}
export async function createAdvertisementCampaign(input) {
  const {data,error}=await supabase.rpc('advertiser_create_campaign_v2',{
    p_format:input.format,p_title:input.title,p_message:input.message,
    p_media_storage_path:input.media?.path||null,p_media_type:input.media?.mediaType||null,
    p_mime_type:input.media?.mimeType||null,p_file_name:input.media?.fileName||null,
    p_size_bytes:input.media?.sizeBytes||null,p_duration_days:Number(input.durationDays)
  });
  fail(error); return data;
}
export async function getMyAdvertisementCampaigns() {
  const {data,error}=await supabase.from('advertisement_campaigns')
    .select('id,format,title,daily_budget,duration_days,total_amount,payment_status,approval_status,start_at,end_at,rejection_reason,created_at')
    .order('created_at',{ascending:false}).limit(50);
  fail(error); return data||[];
}
