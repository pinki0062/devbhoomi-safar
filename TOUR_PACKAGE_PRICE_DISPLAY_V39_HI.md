# Devbhoomi Safar v39 — Tour Package Price Display

## इस चरण में
- Approved tour package cards पर adult और child दोनों की दर दिखाई जाती है। Adult price के लिए `adult_price` उपलब्ध न होने पर legacy `price` fallback दिखता है।
- Package चुनने के बाद booking screen पर विवरण, adult rate, child rate, passenger count और अनुमानित कुल राशि दिखाई जाती है।
- कुल अनुमान: (वयस्क संख्या × वयस्क दर) + (बच्चों की संख्या × बच्चे की दर)। Server-side `create_tour_booking` अंतिम राशि और दर snapshot तय करता है।

## Live database निरीक्षण
- `tour_packages` में 4 packages हैं और चारों active/approved हैं।
- चारों approved packages में adult_price और child_price दोनों configured हैं।
- मौजूदा RPC `create_tour_booking` server-side adult/child rates पढ़ता है और दोनों rates missing होने पर booking रोकता है।

## जाँच
- `node --check App.js` और `node --check src/services/backend.js` पास।
- Android पर वास्तविक booking/payment test अभी नहीं किया गया है। Payment gateway चयन/credentials अलग से बाकी हैं।
