import { supabase } from '../services/supabase';

const unwrap = ({ data, error }) => {
  if (error) throw new Error(error.message || 'Advertisement admin request failed');
  return data;
};

export async function listAdvertisementCampaignsForAdmin() {
  const { data, error } = await supabase.rpc('admin_list_advertisement_campaigns');
  return unwrap({ data, error }) || [];
}

export async function listAdvertisementPackageRatesForAdmin() {
  const { data, error } = await supabase.from('advertisement_package_rates')
    .select('id,format,duration_days,package_price,gst_percent,active,updated_at')
    .order('format', { ascending: true })
    .order('duration_days', { ascending: true });
  return unwrap({ data, error }) || [];
}

export async function saveAdvertisementPackageRateForAdmin(input) {
  const price = Number(input.packagePrice);
  const gst = Number(input.gstPercent);
  const days = Number(input.durationDays);
  if (!['ticker', 'poster'].includes(input.format)) throw new Error('Invalid advertisement format.');
  if (!Number.isInteger(days) || days < 1 || days > 90) throw new Error('Duration must be between 1 and 90 days.');
  if (!Number.isFinite(price) || price < 0) throw new Error('Package price cannot be negative.');
  if (!Number.isFinite(gst) || gst < 0 || gst > 100) throw new Error('GST must be between 0 and 100 percent.');

  const { data, error } = await supabase.rpc('admin_set_advertisement_package_rate', {
    p_format: input.format,
    p_duration_days: days,
    p_package_price: price,
    p_gst_percent: gst,
    p_active: input.active !== false
  });
  return unwrap({ data, error });
}

export async function reviewAdvertisementCampaignForAdmin(campaignId, decision, rejectionReason = null) {
  if (!campaignId) throw new Error('Campaign ID is required.');
  if (!['approved', 'rejected', 'paused'].includes(decision)) throw new Error('Invalid campaign decision.');
  const { data, error } = await supabase.rpc('admin_review_advertisement_campaign', {
    p_campaign_id: campaignId,
    p_decision: decision,
    p_rejection_reason: rejectionReason
  });
  return unwrap({ data, error });
}
