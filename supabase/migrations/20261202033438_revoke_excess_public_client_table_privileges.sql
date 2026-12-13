-- Remove structural table privileges that bypass normal row-level controls.
REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN
ON ALL TABLES IN SCHEMA public
FROM anon, authenticated;

-- Keep future tables created by postgres from receiving these client privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN ON TABLES FROM anon, authenticated;
