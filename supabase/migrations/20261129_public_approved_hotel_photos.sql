-- Additive migration matching the policies executed manually in Supabase.
-- No existing policies are dropped or replaced. Hotel documents remain private.
CREATE POLICY "Customers view approved hotel images"
ON public.hotel_images
FOR SELECT
TO anon, authenticated
USING (
  approval_status = 'approved'
  AND EXISTS (
    SELECT 1
    FROM public.hotels h
    WHERE h.id = hotel_images.hotel_id
      AND h.approval_status = 'approved'
  )
);

CREATE POLICY "Customers access approved hotel image files"
ON storage.objects
FOR SELECT
TO anon, authenticated
USING (
  bucket_id = 'hotel-images'
  AND EXISTS (
    SELECT 1
    FROM public.hotel_images hi
    JOIN public.hotels h ON h.id = hi.hotel_id
    WHERE hi.storage_path = storage.objects.name
      AND hi.approval_status = 'approved'
      AND h.approval_status = 'approved'
  )
);
