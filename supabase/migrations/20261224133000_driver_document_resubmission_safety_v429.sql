-- v429: Re-uploading any mandatory document invalidates previous driver approval.
-- Branch-only. Do not apply to Live Supabase without explicit approval.
CREATE OR REPLACE FUNCTION public.guard_driver_required_document_upload()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE v_status text;
BEGIN
  IF NEW.document_type IN ('identity','license','rc','pollution','insurance','fitness','live_photo') THEN
    SELECT verification_status INTO v_status
    FROM public.driver_profiles
    WHERE user_id=NEW.driver_id
    FOR UPDATE;

    IF v_status='approved' THEN
      UPDATE public.driver_profiles
      SET verification_status='pending',online=false
      WHERE user_id=NEW.driver_id;

      UPDATE public.vehicles SET active=false WHERE driver_id=NEW.driver_id;

      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
      VALUES(auth.uid(),'driver_auto_returned_to_pending','driver',NEW.driver_id,
        jsonb_build_object(
          'reason','required_document_reuploaded',
          'document_type',NEW.document_type,
          'document_id',NEW.id,
          'vehicle_id',NEW.vehicle_id,
          'required_driver_documents',ARRAY['identity','license','live_photo'],
          'required_vehicle_documents',ARRAY['rc','pollution','insurance','fitness']
        ));
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION public.guard_driver_required_document_upload() FROM PUBLIC,anon,authenticated;
