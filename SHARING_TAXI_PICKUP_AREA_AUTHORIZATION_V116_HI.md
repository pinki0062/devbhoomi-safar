# Sharing Taxi Pickup Area Authorization — v116

## क्या बदला
- Sharing Taxi प्रकाशित करते समय Driver को अपना Pickup Service Area चुनना अनिवार्य है।
- Pickup Area Driver के `service_areas` में होना चाहिए, Active होना चाहिए और यदि Admin ने सीमा तय की है तो `admin_service_areas` में भी होना चाहिए।
- केवल Approved Driver, Online Driver और Approved/Active Vehicle से Trip प्रकाशित हो सकती है।
- पुरानी 6 और 12 argument वाली create RPC signatures का execute access बंद किया गया; नई 13-argument signature authenticated users के लिए है।
- Trip पर Pickup Area ID, जिला और Locality snapshot सेव होता है।
- Driver की अपनी Sharing Trip सूची में जिला/Locality लौटते हैं और Customer card पर Pickup Area दिखता है।
- उत्तराखंड के 13 जिलों के मौजूदा Service Area records जस के तस रखे गए; कोई Terrain या locality अनुमान से नहीं बदली गई।

## Validation
- Database migration सफलतापूर्वक लागू हुई।
- RPC grants/arguments और 13 जिलों की सूची Supabase से verify की गई।
- वास्तविक Driver/Vehicle/Passenger के साथ end-to-end test अभी नहीं हुआ है; live records की उपलब्धता के बिना इसे सफल घोषित नहीं किया गया।
- पुरानी Trips में Pickup Area snapshot NULL रहेगा; नई प्रकाशित Trips में यह अनिवार्य है।
