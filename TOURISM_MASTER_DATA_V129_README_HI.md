# Devbhoomi Safar v129 — Tourism Master Data

- कुल प्रारंभिक रिकॉर्ड: **61**
- कवरेज: गढ़वाल और कुमाऊँ के 13 जिले
- सभी नए रिकॉर्ड `draft` हैं; कोई रिकॉर्ड प्रकाशित नहीं किया गया।
- मौजूदा सेम मुखेम रिकॉर्ड को छुआ नहीं गया।
- ऊँचाई, GPS निर्देशांक, ट्रेक दूरी और सड़क पहुँच जहाँ सत्यापित नहीं थे, वहाँ खाली रखे गए हैं।
- SQL `ON CONFLICT DO NOTHING` इस्तेमाल करता है; मौजूदा district+slug रिकॉर्ड overwrite नहीं होंगे।

## फाइलें
- `TOURISM_MASTER_DATA_V129.json`: मशीन-पठनीय डेटा
- `TOURISM_MASTER_DATA_V129.csv`: समीक्षा/स्प्रेडशीट
- `TOURISM_MASTER_DATA_V129_DRAFT_INSERT.sql`: वैकल्पिक draft-only insert script

## स्रोत और सत्यापन सीमा
यह प्रारंभिक क्यूरेशन उत्तराखंड पर्यटन विकास बोर्ड की सार्वजनिक destination सूची, पर्यटन मानचित्र और पर्यटन नीति के आधार पर है। हर स्थानीय विवरण, जिला-सीमा, मौसमी पहुँच, अनुमति, और संचालन स्थिति को अलग से सत्यापित करना बाकी है। इसलिए डेटा को ग्राहक ऐप पर प्रकाशित करने के लिए तैयार न मानें।

मुख्य स्रोत:
- https://www.uttarakhandtourism.gov.in/public/search
- https://uttarakhandtourism.gov.in/assets/media/Tourist-Map-Uttarakhand.pdf
- https://uttarakhandtourism.gov.in/assets/pdf/Tourism-Policy_0.pdf

## सुरक्षा
SQL चलाने से पहले Admin `tourism_management` अनुमति और RLS की पुष्टि करें। इस फाइल में कोई service-role key या secret नहीं है।
