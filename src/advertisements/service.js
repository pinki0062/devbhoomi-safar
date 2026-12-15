import { supabase } from '../services/supabase';

const fail = (error) => { if (error) throw new Error(error.message || 'Advertisement request failed'); };
export async function getAdvertisementBookingPackages() {
  const { data, error } = await supabase.from('advertisement_pricing')
    .select('format,daily_min,daily_max,platform_fee_percent,gst_percent,min_days,max_days')
    .eq('active', true);
  fail(error);
  return data || [];
}
export async function uploadAdvertiserMedia(asset, userId) {
  if (!asset?.uri || !userId) throw new Error('Login and select a media file first.');
  const name = String(asset.fileName || asset.uri.split('/').pop() || 'ad-media').replace(/[^a-zA-Z0-9._-]/g, '_');
  const ext = (name.split('.').pop() || '').toLowerCase();
  const allowed = {
    jpg:['image/jpeg','image'],jpeg:['image/jpeg','image'],png:['image/png','image'],
    webp:['image/webp','image'],mp4:['video/mp4','video'],mov:['video/quicktime','video'],
    webm:['video/webm','video'], '3gp':['video/3gpp','video']
  };
  if (!allowed[ext]) throw new Error('Only JPG, PNG, WEBP, MP4, MOV, WEBM and 3GP files are supported.');
  if (asset.fileSize && asset.fileSize > 50 * 1024 * 1024) throw new Error('Maximum media size is 50 MB.');
  const [mime, kind] = allowed[ext];
  const response = await fetch(asset.uri);
  if (!response.ok) throw new Error('Could not read selected media.');
  const blob = await response.blob();
  if (!blob.size || blob.size > 50 * 1024 * 1024) throw new Error('Media is empty or exceeds 50 MB.');
  const path = `advertiser-campaigns/${userId}/${Date.now()}-${name}`;
  const { error } = await supabase.storage.from('advertisement-images').upload(path, blob, {
    contentType: mime, upsert: false
  });
  fail(error);
  return { path, mediaType: kind, mimeType: mime, fileName: name, sizeBytes: blob.size };
}
export async function createAdvertisementCampaign(input) {
  const { data, error } = await supabase.rpc('advertiser_create_campaign', {
    p_format: input.format,
    p_title: input.title,
    p_message: input.message,
    p_media_storage_path: input.mediaPath || null,
    p_daily_budget: Number(input.dailyBudget),
    p_duration_days: Number(input.durationDays)
  });
  fail(error);
  return data;
}
export async function getMyAdvertisementCampaigns() {
  const { data, error } = await supabase.from('advertisement_campaigns')
    .select('id,format,title,daily_budget,duration_days,total_amount,payment_status,approval_status,start_at,end_at,rejection_reason,created_at')
    .order('created_at', { ascending: false }).limit(50);
  fail(error);
  return data || [];
}
