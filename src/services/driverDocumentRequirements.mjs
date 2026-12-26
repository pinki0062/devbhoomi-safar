export const DRIVER_DOCUMENT_TYPES = ['identity', 'license', 'live_photo'];
export const VEHICLE_DOCUMENT_TYPES = ['rc', 'pollution', 'insurance', 'fitness', 'permit'];
export const EXPIRY_DOCUMENT_TYPES = ['license', 'pollution', 'insurance', 'fitness', 'permit'];
export const DRIVER_DOCUMENT_LABELS = {identity:'Aadhaar Card',license:'Driving Licence',live_photo:'Live Photo',rc:'Vehicle RC',pollution:'Pollution Certificate',insurance:'Insurance',fitness:'Fitness Certificate',permit:'Taxi / Commercial Permit'};
export const indiaDate = () => new Date(Date.now() + 330 * 60000).toISOString().slice(0, 10);
export function documentApprovalBlock(row, today = indiaDate()) {
  if (VEHICLE_DOCUMENT_TYPES.includes(row.document_type) && !row.vehicle_id) return 'सही वाहन से दस्तावेज़ जोड़ें।';
  if (DRIVER_DOCUMENT_TYPES.includes(row.document_type) && row.vehicle_id) return 'Driver का व्यक्तिगत दस्तावेज़ वाहन से नहीं जुड़ना चाहिए।';
  if (EXPIRY_DOCUMENT_TYPES.includes(row.document_type) && (!row.expires_at || row.expires_at < today)) return 'मान्य समाप्ति तारीख वाला नया दस्तावेज़ चाहिए।';
  return '';
}
export function getDriverDocumentChecklist(documents = [], vehicles = [], today = indiaDate()) {
  const latest = (type, vehicleId) => documents.filter(d => d.document_type === type && (d.vehicle_id || null) === vehicleId)
    .sort((a,b) => (Date.parse(b.created_at || 0) - Date.parse(a.created_at || 0)) || String(b.id || '').localeCompare(String(a.id || '')))[0];
  const slot = (type, vehicleId) => {
    const document = latest(type, vehicleId);
    const status = !document ? 'missing' : documentApprovalBlock(document, today) ? 'expired' : document.review_status || 'pending';
    return {type, label:DRIVER_DOCUMENT_LABELS[type], status, document};
  };
  const personal = DRIVER_DOCUMENT_TYPES.map(type => slot(type, null));
  const byVehicle = vehicles.map(vehicle => ({vehicle, documents:VEHICLE_DOCUMENT_TYPES.map(type => slot(type, vehicle.id))}));
  const all = [...personal, ...byVehicle.flatMap(group => group.documents)];
  const approved = all.filter(d => d.status === 'approved').length;
  return {personal, byVehicle, total:all.length, approved, ready:byVehicle.length > 0 && approved === all.length};
}
