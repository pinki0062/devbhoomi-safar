-- v434: Also revoke future-start replacement authorizations on mandatory document re-upload.
-- Branch-only. Do NOT apply to Live Supabase without explicit user approval.
CREATE OR REPLACE FUNCTION public.guard_driver_required_document_upload()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE
  v_status text;
  v_revoked integer := 0;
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

    -- Revoke every authorization that has not ended yet, including those
    -- whose approved start time is in the future.
    UPDATE public.vehicle_driver_authorizations
    SET revoked_at=now(),revoked_by=auth.uid()
    WHERE replacement_driver_id=NEW.driver_id
      AND revoked_at IS NULL
      AND ends_at > now();
    GET DIAGNOSTICS v_revoked = ROW_COUNT;

    UPDATE public.vehicle_driver_change_requests
    SET status='expired',updated_at=now(),
        admin_note=concat_ws(' | ',nullif(admin_note,''),'Replacement driver re-uploaded a mandatory document; authorization revoked pending fresh verification.')
    WHERE replacement_driver_id=NEW.driver_id
      AND status='approved'
      AND ends_at > now();

    IF v_revoked > 0 THEN
      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
      VALUES(auth.uid(),'replacement_driver_authorizations_revoked','driver',NEW.driver_id,
        jsonb_build_object('reason','mandatory_document_resubmitted',
          'document_type',NEW.document_type,'document_id',NEW.id,
          'revoked_authorization_count',v_revoked));
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.guard_driver_required_document_upload() FROM PUBLIC,anon,authenticated;
