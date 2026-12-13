# Devbhoomi Safar v200

v199 के सभी मौजूदा modules और subscription safety बदलाव सुरक्षित रखते हुए OpenRouteService Free Directions/Geocoding integration जोड़ा गया है। Supabase Edge Function `google-maps-proxy` version 8 deploy हुई है। Secret `ORS_API_KEY` Supabase Edge Function Secrets में होना चाहिए। Google Places API dependency route calculation के लिए हटा दी गई है; device geocoder suggestion fallback है। Android end-to-end testing अभी बाकी है। विस्तृत निर्देश: `OPENROUTESERVICE_FREE_INTEGRATION_V200_HI.md`.
