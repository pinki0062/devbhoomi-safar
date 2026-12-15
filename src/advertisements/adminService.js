import { supabase } from '../services/supabase';

const unwrap = ({ data, error }) => {
  if (error) throw new Error(error.message || 'Advertisement admin request failed');
  return data;
};
export async function listAdvertisementCampaignsForAdmin() {
  const { data, error } = await supabase.rpc('admin_list_advertisement_campaigns');
  return unwrap({ data, error }) || [];
}
export async function saveAdvertisementPricingForAdmin(input) {
  const { data, error } = await supabase.rpc('admin_set_advertisement_pricing', {
    p_format: input.format,
    p_daily_min: Number(input.dailyMin),
    p_daily_max: Number(input.dailyMax),
    p_platform_fee_percent: Number(input.platformFeePercent || 0),
    p_gst_percent: Number(input.gstPercent || 0),
    p_min_days: Number(input.minDays),
    p_max_days: Number(input.maxDays),
    p_active: !!input.active
  });
  return unwrap({ data, error });
}
export async function reviewAdvertisementCampaignForAdmin(campaignId, decision, rejectionReason = null) {
  const { data, error } = await supabase.rpc('admin_review_advertisement_campaign', {
    p_campaign_id: campaignId,
    p_decision: decision,
    p_rejection_reason: rejectionReason
  });
  return unwrap({ data, error });
}
