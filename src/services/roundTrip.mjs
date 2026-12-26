// The server recomputes both road routes and validates the reservation. These
// client helpers only validate the form and bind the displayed quote to it.
export function personalRoundTripInput(form, departure, returning, language='hi') {
  if (!(departure instanceof Date)||!Number.isFinite(departure.getTime())||!(returning instanceof Date)||!Number.isFinite(returning.getTime())||returning<=departure) throw new Error(language==='hi'?'जाने के बाद की वापसी तारीख और समय चुनें।':'Choose a return date and time after departure.');
  const point = key => form[key] === '' || form[key] == null ? null : Number(form[key]);
  return {vehicle_category:form.vehicle,pickup:form.pickup,drop:form.drop,scheduled_at:departure.toISOString(),return_at:returning.toISOString(),
    pickup_latitude:point('pickup_latitude'),pickup_longitude:point('pickup_longitude'),drop_latitude:point('drop_latitude'),drop_longitude:point('drop_longitude'),pickup_place_id:form.pickup_place_id||null,drop_place_id:form.drop_place_id||null,stops:(form.stops||[]).filter(s=>String(s.address||'').trim()).slice(0,2),language};
}
export function roundTripQuoteKey(input) { return JSON.stringify(input); }
export function roundTripQuoteMatches(quote,input) {return !!quote?.round_trip&&!!quote?.availability_id&&Number.isFinite(Number(quote.total_fare))&&Number(quote.total_fare)>0&&quote.requestKey===roundTripQuoteKey(input);}
