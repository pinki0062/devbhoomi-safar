# V19 बदलाव

- Admin panel में Owner / Operator Management menu जोड़ा।
- Operator जोड़ने, चुने हुए permission labels सहेजने और Operator activate/deactivate करने के लिए UI जोड़ा।
- Supabase backend में Owner-only RPC calls जोड़े।
- `admin_accounts.permission_set` JSONB column और migration जोड़ी।
- Live Supabase / Android testing अभी नहीं हुई। पुरानी Admin RPCs पर per-permission server enforcement अगला security काम है।
