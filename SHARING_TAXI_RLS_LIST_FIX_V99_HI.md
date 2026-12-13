# v99 — Sharing Taxi List RPC Security Fix

## समस्या मिली
`shared_taxi_trips` और `shared_taxi_bookings` पर RLS enabled है, लेकिन कोई SELECT policy नहीं है। दो list RPC (`driver_list_my_sharing_trips`, `get_my_sharing_bookings`) SECURITY INVOKER थीं। इसलिए authenticated users के लिए RLS के कारण list results खाली आ सकते थे।

## Fix
- दोनों list RPC अब SECURITY DEFINER हैं, fixed `search_path` के साथ।
- Driver RPC केवल `t.driver_id = auth.uid()` वाली trips और उन्हीं trips की confirmed booking counts/seats लौटाती है।
- Customer RPC केवल `b.customer_id = auth.uid()` वाली bookings लौटाती है।
- `auth.uid()` NULL होने पर कोई row नहीं लौटती।
- PUBLIC/anon execute revoke, authenticated execute grant।
- कोई direct table SELECT policy नहीं जोड़ी; इससे दूसरे Customers/Drivers की निजी booking details खुलने से बचती हैं।

## Verification
Live Supabase verification: दोनों functions SECURITY DEFINER=true, anon execute=false, authenticated execute=true।
Existing backend already calls these RPCs; no Expo screen change required.
