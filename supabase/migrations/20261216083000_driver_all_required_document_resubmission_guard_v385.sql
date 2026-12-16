-- v385: Any re-upload of a document required for driver approval
-- invalidates the previous approval and takes the driver/vehicles offline.
CREATE OR REPLACE FUNCTION public.guard_driver_required_document_upload()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_status text;
BEGIN
  IF NEW.document_type IN ('license','rc','pollution','insurance','live_photo') THEN
    SELECT verification_status INTO v_status
    FROM public.driver_profiles
    WHERE user_id=NEW.driver_id
    FOR UPDATE;

    IF v_status='approved' THEN
      UPDATE public.driver_profiles
      SET verification_status='pending', online=false
      WHERE user_id=NEW.driver_id;

      UPDATE public.vehicles SET active=false WHERE driver_id=NEW.driver_id;

      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
      VALUES(auth.uid(),'driver_auto_returned_to_pending','driver',NEW.driver_id,
        jsonb_build_object('reason','required_document_reuploaded',
          'document_type',NEW.document_type,'document_id',NEW.id,
          'required_documents',ARRAY['license','rc','pollution','insurance','live_photo']));
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.guard_driver_required_document_upload() FROM PUBLIC, anon, authenticated;
