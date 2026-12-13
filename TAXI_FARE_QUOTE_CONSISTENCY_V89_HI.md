# Taxi Fare Quote Consistency — v89

- Customer fare preview now calls `quote_taxi_fare_for_pickup` on Supabase.
- Pickup locality to Hilly/Plain matching now happens server-side, not by downloading the service-area list to the app.
- The quote RPC uses the same longest-locality matching and Auto eligibility rules as taxi booking creation.
- The final booking RPC still recalculates and stores its own fare snapshot server-side; the preview is not trusted as the booking price.
- No terrain classifications or fare rates were invented or inserted.

Apply the included migration to the connected Supabase project before using this ZIP build.
