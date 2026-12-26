-- Append to staging-hotel-identity-rollback.sql in the same BEGIN/ROLLBACK.
-- Synthetic object metadata only, never upload or read real files.
SET LOCAL ROLE anon;
DO $$DECLARE prefix text:='00000000-0000-4000-8900-000000000602/00000000-0000-4000-8901-000000000602/';BEGIN
 PERFORM set_config('request.jwt.claim.sub','',true);
 IF NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-images' AND name=prefix||'fixture-photo-1.jpg') THEN RAISE EXCEPTION 'approved public hotel photo hidden';END IF;
 IF EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-documents' AND name LIKE prefix||'%') THEN RAISE EXCEPTION 'anonymous private document metadata leaked';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
DO $$DECLARE owner uuid:='00000000-0000-4000-8900-000000000602'; unrelated uuid:='00000000-0000-4000-8900-000000000603';prefix text:=owner::text||'/00000000-0000-4000-8901-000000000602/';BEGIN
 PERFORM set_config('request.jwt.claim.sub',unrelated::text,true);
 IF NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-images' AND name=prefix||'fixture-photo-1.jpg') THEN RAISE EXCEPTION 'approved customer hotel photo hidden';END IF;
 IF EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-documents' AND name LIKE prefix||'%') THEN RAISE EXCEPTION 'unrelated customer sees private document metadata';END IF;
 BEGIN
  INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('hotel-images',prefix||'fixture-foreign.jpg',unrelated::text,'{"mimetype":"image/jpeg","size":1024}');
  RAISE EXCEPTION 'unrelated customer upload allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 PERFORM set_config('request.jwt.claim.sub',owner::text,true);
 IF (SELECT count(*) FROM storage.objects WHERE bucket_id='hotel-documents' AND name LIKE prefix||'fixture-%')<>2 THEN RAISE EXCEPTION 'owner cannot read private own document metadata';END IF;
 INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('hotel-images',prefix||'fixture-new.jpg',owner::text,'{"mimetype":"image/jpeg","size":1024}');
 IF NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-images' AND name=prefix||'fixture-new.jpg') THEN RAISE EXCEPTION 'owner cannot read pending own photo metadata';END IF;
 PERFORM set_config('request.jwt.claim.sub',unrelated::text,true);
 IF EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='hotel-images' AND name=prefix||'fixture-new.jpg') THEN RAISE EXCEPTION 'unapproved photo metadata leaked';END IF;
END$$;
RESET ROLE;
SELECT 'PASS: approved anonymous/customer photo metadata, private owner document read, unrelated upload denied, unapproved photo hidden; synthetic storage objects rolled back' AS storage_roles_qa;
