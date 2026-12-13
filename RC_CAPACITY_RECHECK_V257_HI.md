# Devbhoomi Safar v257 — नई RC पर Capacity दोबारा जाँच

- नई/latest RC upload या उसकी review स्थिति बदलने पर उस Driver के पुराने vehicle capacity approvals invalidate होंगे।
- संबंधित वाहन inactive और pending होंगे; RC passenger capacity तथा verification metadata reset होंगे।
- Admin को latest RC देखकर Passenger Capacity फिर से verify करनी होगी।
- पुराने (latest न रहने वाले) RC रिकॉर्ड में बदलाव से नई RC का approval invalidate नहीं होगा।

## जरूरी लागू करने की शर्त

`supabase/migrations/20261207190000_invalidate_vehicle_rc_capacity_on_new_rc_v257.sql` को पहले staging Supabase पर लागू करके जाँचें। Live database पर स्वतः लागू नहीं किया गया है। v256 की activation-gate migration भी क्रम से लागू होना आवश्यक है।

## APK स्थिति

यह ZIP source + migration update है, APK build नहीं। Native ML Kit OCR अभी जोड़ा/compile/test नहीं हुआ है।
