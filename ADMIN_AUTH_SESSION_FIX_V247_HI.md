# Admin Authentication Session Fix – v247

- Admin entry अब 5 logo taps के बाद पहले Supabase persisted session जाँचता है।
- यदि OTP login नहीं है, तो स्पष्ट Hindi/English संदेश दिखेगा और Admin Secret screen नहीं खुलेगी।
- Secret verify करते समय भी session दोबारा जाँचा जाता है ताकि `Auth session missing!` की जगह उपयोगी संदेश मिले।
- Edge Function की JWT verification और server-side Admin role/secret checks अपरिवर्तित हैं।
- Existing maps, taxi, hotel, parcel और अन्य modules में बदलाव नहीं किया गया।

## जरूरी उपयोग
पहले Home screen पर मोबाइल नंबर से OTP verify करें। फिर logo पर 5 बार tap करें और Admin Secret Code डालें।
