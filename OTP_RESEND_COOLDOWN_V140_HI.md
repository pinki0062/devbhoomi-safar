# Devbhoomi Safar – OTP Resend Cooldown (v140)

## बदलाव
- Login screen में OTP भेजने के बाद 60 सेकंड का client-side resend cooldown जोड़ा गया।
- Countdown पूरा होने तक Resend OTP button disabled रहेगा और शेष समय दिखेगा।
- OTP resend होने पर पुराना input code साफ होगा और cooldown फिर 60 सेकंड से शुरू होगा।
- Phone number बदलने पर OTP state, code और cooldown reset होंगे ताकि पुराने नंबर का OTP गलत नंबर के साथ verify न हो।
- Shared Button component अब `disabled` prop को वास्तविक TouchableOpacity disable state में लागू करता है; इससे पहले से दिए गए disabled props भी अब प्रभावी हैं।
- OTP भेजने और verify करने का मौजूदा Supabase flow नहीं बदला गया।

## सुरक्षा सीमा
यह 60 सेकंड का cooldown केवल ऐप UI पर client-side नियंत्रण है। यह server-side abuse protection या Supabase Auth rate limits का विकल्प नहीं है। Supabase Phone Provider/Twilio configuration अभी भी आवश्यक है; वास्तविक SMS delivery का परीक्षण इसके बिना संभव नहीं।

## परीक्षण
- `node --check App.js` सफल।
- `node --check src/services/backend.js` सफल।
- वास्तविक SMS OTP delivery / Android runtime test अभी लंबित है।
