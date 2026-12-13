# Devbhoomi Safar v235 – UI visibility fix

## बदलाव
- Home screen पर Parcel Booking का अलग card जोड़ा गया है।
- Customer panel में Parcel menu को service switch OFF होने पर भी दिखाया जाएगा।
- Parcel service OFF होने पर booking submit सुरक्षित रूप से रोकी जाएगी; Admin द्वारा service ON किए बिना booking create नहीं होगी।
- Home screen पर Hotel Owner Registration का स्पष्ट shortcut जोड़ा गया है।
- Hotel panel में Registration menu का नाम स्पष्ट किया गया है: Hotel / Homestay Registration.
- Android versionCode 227 से 228 किया गया है।

## जरूरी टेस्ट
- OTP login के बाद Parcel card और form खुलना।
- Parcel switch OFF पर submit block होना।
- Parcel switch ON पर booking flow end-to-end test करना।
- Hotel Owner Registration shortcut, declaration acceptance, form submit और Admin approval flow test करना।
- Existing taxi, Google Maps, GPS और OTP flows regression test करना।

यह source/UI patch है; Android APK अभी इस ZIP में शामिल नहीं है और end-to-end testing पास होने का दावा नहीं है।
