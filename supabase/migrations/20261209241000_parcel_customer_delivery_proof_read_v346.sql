DROP POLICY IF EXISTS "Parcel customers read own delivery proof" ON storage.objects;
CREATE POLICY "Parcel customers read own delivery proof" ON storage.objects FOR SELECT TO authenticated USING (
 bucket_id='parcel-private' AND EXISTS (
  SELECT 1 FROM public.parcel_bookings pb WHERE pb.customer_id=auth.uid() AND pb.status='delivered'
   AND (pb.delivery_proof_path=name OR pb.delivery_signature_path=name)
 )
);
