# होटल मॉड्यूल v226 — Confirmed Owner Contact

- Customer hotel listing में owner phone शामिल नहीं है।
- Customer के अपने hotel booking group पर केवल `booking_status = confirmed` होने पर `customer_get_confirmed_hotel_owner_contact` RPC मालिक का नाम/फोन लौटाता है।
- RPC `auth.uid()` से customer ownership जाँचता है; अनुमानित या दूसरे customer की booking पर संपर्क नहीं देता।
- ग्राहक की Booking History में Confirmed स्थिति पर मालिक का नंबर देखने और Call करने का बटन जोड़ा गया।
- SQL migration: `20261205_hotel_confirmed_owner_contact_v225.sql`
- Taxi flow में बदलाव नहीं।
