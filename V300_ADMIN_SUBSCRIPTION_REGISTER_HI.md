# v300 Admin Subscription Register

- Admin Owner/role-checked RPC `admin_list_partner_subscriptions()` जोड़ा गया।
- Driver, Hotel Owner और Vehicle Owner की subscription स्थिति, partner name/phone, plan, trial expiry और paid-period expiry पढ़ी जा सकती है।
- Expired trial/paid period को read-time पर `expired` दिखाया जाता है; कोई payment या renewal अपने-आप नहीं होता।
- Admin Subscription Management स्क्रीन में category-wise register और partner select action जोड़ा गया।
- Supabase migration deploy और live role/RLS validation अभी आवश्यक है।
