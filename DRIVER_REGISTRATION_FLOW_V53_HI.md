# Devbhoomi Safar — Driver Registration Flow v53

## इस अपडेट में
- Driver registration अब `service_areas` के UUID array में free-text नाम नहीं भेजता; इससे invalid UUID registration error से बचाव होता है।
- यदि Driver Profile पहले से मौजूद है, तो registration दोबारा submit करने पर अनावश्यक UPDATE नहीं किया जाता (driver profile के लिए self-update policy उपलब्ध नहीं है)।
- Vehicle जोड़ने और Driver document upload करने से पहले backend Driver Profile की मौजूदगी जाँचता है।
- App में Vehicle, Documents और Sharing Trip pages खोलने से पहले registration check होता है।
- Sharing Trip प्रकाशित करने के लिए Driver Profile Approved और कम-से-कम एक Vehicle Approved/Active होना UI पर भी जाँचा जाता है; backend enforcement अलग से लागू रहता है।
- Driver के My Vehicles पेज पर Profile status, Vehicle review status और Active/Inactive स्थिति दिखाई जाती है।
- Registration पेज पर Licence, RC, Identity और Vehicle approval का क्रम बताया जाता है।

## अभी शेष
- Driver के लिए active service-area picker/selection और Admin द्वारा driver-to-area assignment UI अभी नहीं बना है। इसलिए registration में `service_areas` खाली रखा जाता है; free-text को UUID में बदलने का अनुमान नहीं लगाया जाता।
- वास्तविक OTP, storage upload, Admin review और Android end-to-end परीक्षण अंतिम परीक्षण चरण में करना है।

## सुरक्षा
- RLS और server-side RPC checks यथावत हैं। यह UI सुधार backend approval नियमों का विकल्प नहीं है।
