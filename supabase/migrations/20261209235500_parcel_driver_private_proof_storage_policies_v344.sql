DROP POLICY IF EXISTS "Parcel drivers upload assigned delivery proof" ON storage.objects;
CREATE POLICY "Parcel drivers upload assigned delivery proof" ON storage.objects FOR INSERT TO authenticated WITH CHECK (
 bucket_id='parcel-private' AND (storage.foldername(name))[1]=auth.uid()::text AND EXISTS (
  SELECT 1 FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id
  WHERE st.driver_id=auth.uid() AND pb.status='in_transit' AND (
   split_part(name,'/',2) LIKE ('parcel-delivery-'||pb.id::text||'-%') OR split_part(name,'/',2) LIKE ('parcel-signature-'||pb.id::text||'-%')
  )
 )
);
DROP POLICY IF EXISTS "Parcel drivers read own delivery proof" ON storage.objects;
CREATE POLICY "Parcel drivers read own delivery proof" ON storage.objects FOR SELECT TO authenticated USING (
 bucket_id='parcel-private' AND (storage.foldername(name))[1]=auth.uid()::text AND EXISTS (
  SELECT 1 FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id
  WHERE st.driver_id=auth.uid() AND (pb.delivery_proof_path=name OR pb.delivery_signature_path=name)
 )
);
