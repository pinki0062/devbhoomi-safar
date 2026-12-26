export function hotelStatus(status,lang='hi') {
  const names={pending:['मंजूरी बाकी','Pending approval'],approved:['मंजूर','Approved'],rejected:['नामंजूर','Rejected']};
  return (names[status]||['स्थिति उपलब्ध नहीं','Status unavailable'])[lang==='hi'?0:1];
}
export function hotelName(name,lang='hi') {
  const value=String(name||'').trim();
  return displayLocation(value) || (lang==='hi'?'होटल':'Hotel');
}
export function displayLocation(address) {
  const value=String(address||'').trim();
  return value && !/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/i.test(value) ? value : '';
}
export function hotelSubtitle(hotel,lang='hi') {
  return [hotelStatus(hotel.approval_status,lang),displayLocation(hotel.address)].filter(Boolean).join(' · ');
}
export function hotelImageType(type,lang='hi') {
  const labels={exterior:['बाहरी फोटो','Exterior photo'],room:['कमरे की फोटो','Room photo'],gallery:['अन्य फोटो','Other photo']};
  return (labels[type]||['फोटो','Photo'])[lang==='hi'?0:1];
}
