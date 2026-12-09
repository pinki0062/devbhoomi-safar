import json
import sys
from pathlib import Path
p = Path(sys.argv[1])
app = p / "App.js"
s = app.read_text(encoding="utf-8")
cfg = json.loads((p / "app.json").read_text(encoding="utf-8"))
replacements = [
("history: 'बुकिंग हिस्ट्री', notifications: 'सूचनाएँ / Notifications',","history: 'बुकिंग हिस्ट्री', notifications: 'सूचनाएँ / Notifications', messageCenter: 'मैसेज सेंटर / Message Center',"),
("history: 'Booking History', notifications: 'Notifications',","history: 'Booking History', notifications: 'Notifications', messageCenter: 'Message Center',"),
("'serviceAreas', 'notifications', 'financialManagement'","'serviceAreas', 'messageCenter', 'notifications', 'financialManagement'"),
("const icons = { notifications: '🔔', auditLogs: '🧾',","const icons = { notifications: '🔔', messageCenter: '📩', auditLogs: '🧾',"),
("      subscriptionPayments: ['finance'],","      subscriptionPayments: ['finance'],\n      messageCenter: ['partner_messaging'],"),
]
for old,new in replacements:
    if old not in s: raise SystemExit("Missing source anchor: "+old[:80])
    s=s.replace(old,new,1)
marker = """    if (page === 'notifications') {
      return <>
        {role === 'admin' ? <View style={{backgroundColor:'#fff',borderRadius:12,padding:14,marginBottom:14,borderWidth:1,borderColor:'#DCE7EF'}}>"""
separate = """    if (page === 'messageCenter') {
      return <View style={{backgroundColor:'#fff',borderRadius:12,padding:14,marginBottom:14,borderWidth:1,borderColor:'#DCE7EF'}}>
        <Text style={styles.sectionTitle}>{lang === 'hi' ? 'मैसेज सेंटर' : 'Message Center'}</Text>
        <Text style={styles.cardSub}>{lang === 'hi' ? 'Driver या Hotel Owner को निजी संदेश भेजें, या पूरी टीम को एक साथ संदेश भेजें।' : 'Send a private message to a Driver or Hotel Owner, or message an entire group.'}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:6,marginBottom:8}}>
          {[['all_drivers','सभी Drivers'],['all_hotels','सभी Hotel Owners'],['driver','एक Driver'],['hotel','एक Hotel Owner']].map(([value,labelText]) => <Button key={value} title={(adminMessageAudience===value?'✓ ':'')+labelText} color={adminMessageAudience===value?'#1769AA':'#667788'} onPress={() => setAdminMessageAudience(value)} />)}
        </View>
        {['driver','hotel'].includes(adminMessageAudience) ? <TextInput style={styles.input} value={adminMessagePhone} onChangeText={setAdminMessagePhone} keyboardType="phone-pad" placeholder="Partner का registered mobile number" placeholderTextColor="#888" /> : null}
        <TextInput style={styles.input} value={adminMessageTitle} onChangeText={setAdminMessageTitle} maxLength={120} placeholder="Message Title / संदेश का शीर्षक" placeholderTextColor="#888" />
        <TextInput style={[styles.input,{minHeight:100,textAlignVertical:'top'}]} value={adminMessageBody} onChangeText={setAdminMessageBody} multiline maxLength={2000} placeholder="Message लिखें…" placeholderTextColor="#888" />
        <Button title={lang === 'hi' ? 'संदेश भेजें' : 'Send Message'} onPress={() => runBusy(async () => {
          const count = await adminSendPartnerMessage(adminMessageAudience,adminMessagePhone,adminMessageTitle,adminMessageBody);
          Alert.alert(lang === 'hi' ? 'संदेश भेज दिया गया' : 'Message sent', String(count) + ' partner(s) received an in-app notification.');
          setAdminMessagePhone(''); setAdminMessageTitle(''); setAdminMessageBody('');
        })} />
        <Text style={styles.cardSub}>{lang === 'hi' ? 'यह संदेश ऐप के Notifications में पहुँचेगा; SMS/WhatsApp नहीं जाएगा।' : 'Delivered to in-app Notifications; no SMS/WhatsApp is sent.'}</Text>
      </View>;
    }
"""
if marker not in s: raise SystemExit("Notifications insertion point missing")
s=s.replace(marker,separate+marker,1)
old = """                  } else if (k === 'notifications') {
                    runBusy(async () => { const rows = await getMyNotifications(); setNotificationRows(rows || []); go('notifications'); });
                  } else if (role === 'admin' && k === 'reports') {"""
new = """                  } else if (k === 'messageCenter' && role === 'admin') {
                    go('messageCenter');
                  } else if (k === 'notifications') {
                    runBusy(async () => { const rows = await getMyNotifications(); setNotificationRows(rows || []); go('notifications'); });
                  } else if (role === 'admin' && k === 'reports') {"""
if old not in s: raise SystemExit("Admin menu navigation anchor missing")
s=s.replace(old,new,1)
app.write_text(s,encoding="utf-8")
cfg["expo"]["android"]["versionCode"]=291
(p/"app.json").write_text(json.dumps(cfg,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
check=app.read_text(encoding="utf-8")
assert "messageCenter: 'मैसेज सेंटर / Message Center'" in check
assert "go('messageCenter')" in check
assert "messageCenter: ['partner_messaging']" in check
assert cfg["expo"]["android"]["package"]=="com.devboomisafar.app"
print("v291 Admin Message Center menu and route verified")
