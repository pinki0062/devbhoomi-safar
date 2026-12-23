-- v425: Apply the document-current guard to all driver-side Sharing and Parcel operations.
-- Branch-only; production approval required.
DO $$
DECLARE sig text; d text; b integer;
BEGIN
 FOREACH sig IN ARRAY ARRAY[
  'public.driver_list_pending_sharing_bookings()',
  'public.driver_review_sharing_booking(uuid,boolean)',
  'public.driver_list_my_sharing_trips()',
  'public.driver_update_sharing_trip_status(uuid,text)',
  'public.driver_cancel_sharing_trip_emergency(uuid,text)',
  'public.driver_list_my_parcel_requests()',
  'public.driver_list_trip_parcels()',
  'public.driver_respond_parcel_request(uuid,text)',
  'public.driver_set_parcel_in_transit(uuid)',
  'public.driver_verify_parcel_otp(uuid,text,text,text,text)',
  'public.create_sharing_trip_from_approved_seat_layout(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'
 ] LOOP
  IF to_regprocedure(sig) IS NULL THEN
    RAISE EXCEPTION 'Required driver operation missing: %',sig;
  END IF;
  SELECT pg_get_functiondef(to_regprocedure(sig)) INTO d;
  b:=position('BEGIN' in upper(d));
  IF b=0 THEN RAISE EXCEPTION 'BEGIN block missing in %',sig; END IF;
  d:=regexp_replace(d,'(?i)\\mbegin\\M','BEGIN' || E'\\n  PERFORM public.driver_require_current_documents(auth.uid());\\n',1);
  EXECUTE d;
 END LOOP;
END $$;
