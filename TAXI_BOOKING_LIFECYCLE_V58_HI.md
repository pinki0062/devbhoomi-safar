# Devbhoomi Safar v58 – Taxi Booking Lifecycle Notifications

## इस संस्करण में
- Taxi booking के status में बदलाव होने पर Customer की `notifications` table में हिन्दी notification जोड़ा जाता है।
- Driver assignment के समय Driver को नई Ride का notification मिलता है।
- Status messages: accepted, driver_arriving, ongoing, completed और cancelled.
- Trigger database-side है, इसलिए App बंद होने पर भी notification record बनेगा। Push notification delivery अलग setup है और इस migration से configure नहीं होती।

## मौजूदा lifecycle
`pending → accepted → driver_arriving → ongoing → completed`

Driver lifecycle RPC केवल assigned driver को वैध अगला status बदलने देता है। Driver list/open ride और acceptance में service area तथा approved vehicle checks लागू हैं।

## ध्यान दें
- Service area matching booking fare snapshot के `pickup_locality` से exact locality match करता है; पुराने records में pickup text fallback है।
- GPS radius/polygon matching अभी शामिल नहीं है।
- Customer cancellation UI/RPC की अलग समीक्षा बाकी है।
- Android end-to-end testing, live push delivery, payment/OTP integration अभी बाकी हैं।
