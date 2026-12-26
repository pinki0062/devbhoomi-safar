-- Additive staging migration. Existing hotel data and previous approvals are not changed.
-- Both mandatory owner documents must be the latest approved document, in the owner's private folder.
CREATE OR REPLACE FUNCTION private.guard_hotel_owner_identity_for_approval()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE required_type text; latest_row public.hotel_documents%ROWTYPE;
BEGIN
  IF NEW.approval_status IS DISTINCT FROM 'approved' THEN RETURN NEW; END IF;
  FOREACH required_type IN ARRAY ARRAY['aadhaar','live_photo'] LOOP
    SELECT d.* INTO latest_row FROM public.hotel_documents d
    WHERE d.hotel_id=NEW.id AND d.owner_id=NEW.owner_id AND d.document_type=required_type
    ORDER BY d.created_at DESC NULLS LAST,d.id DESC LIMIT 1;
    IF NOT FOUND OR latest_row.review_status IS DISTINCT FROM 'approved' OR
       (latest_row.expiry_applicable AND (latest_row.expires_on IS NULL OR latest_row.expires_on < (now() AT TIME ZONE 'Asia/Kolkata')::date))
       OR NOT EXISTS (SELECT 1 FROM storage.objects o
          WHERE o.bucket_id='hotel-documents' AND o.name=latest_row.storage_path
          AND o.owner_id=NEW.owner_id::text
          AND split_part(o.name,'/',1)=NEW.owner_id::text
          AND split_part(o.name,'/',2)=NEW.id::text
          AND cardinality(string_to_array(o.name,'/'))=3)
    THEN RAISE EXCEPTION 'Hotel approval requires latest approved owner Aadhaar and Live Photo' USING ERRCODE='check_violation';
    END IF;
  END LOOP;
  -- Preserve the existing RPC gates even for a direct authorized update.
  IF NOT EXISTS(SELECT 1 FROM public.hotel_images i WHERE i.hotel_id=NEW.id AND i.owner_id=NEW.owner_id AND i.approval_status='approved')
  OR NOT EXISTS(SELECT 1 FROM public.hotel_rooms r JOIN public.room_inventory ri ON ri.room_id=r.id
     WHERE r.hotel_id=NEW.id AND r.active=true AND ri.stay_date >= current_date AND ri.available_count>0)
  THEN RAISE EXCEPTION 'Hotel approval requires approved photo and active future inventory' USING ERRCODE='check_violation';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_hotel_owner_identity_for_approval() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_hotel_owner_identity_approval BEFORE UPDATE OF approval_status ON public.hotels
FOR EACH ROW WHEN (NEW.approval_status='approved')
EXECUTE FUNCTION private.guard_hotel_owner_identity_for_approval();
