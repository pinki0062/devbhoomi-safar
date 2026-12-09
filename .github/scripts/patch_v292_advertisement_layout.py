import json, re, sys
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
for old, new in replacements:
    if old not in s: raise SystemExit("Missing App.js menu anchor: " + old[:90])
    s = s.replace(old, new, 1)

marker = """    if (page === 'notifications') {
      return <>"""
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
          if (!adminMessageTitle.trim() || !adminMessageBody.trim()) throw new Error('शीर्षक और संदेश दोनों भरें।');
          if (['driver','hotel'].includes(adminMessageAudience) && adminMessagePhone.replace(/\\D/g,'').length < 10) throw new Error('सही registered mobile number भरें।');
          const count = await adminSendPartnerMessage(adminMessageAudience,adminMessagePhone,adminMessageTitle,adminMessageBody);
          Alert.alert(lang === 'hi' ? 'संदेश भेज दिया गया' : 'Message sent', String(count) + ' partner(s) received an in-app notification.');
          setAdminMessagePhone(''); setAdminMessageTitle(''); setAdminMessageBody('');
        })} />
        <Text style={styles.cardSub}>{lang === 'hi' ? 'संदेश ऐप के Notifications में जाएगा; SMS/WhatsApp नहीं जाएगा।' : 'Delivered to in-app Notifications; no SMS/WhatsApp is sent.'}</Text>
      </View>;
    }
    if (page === 'notifications') {
      return <>"""
if marker not in s: raise SystemExit("Notifications page anchor missing")
s = s.replace(marker, separate, 1)

pattern = r"\n        \{role === 'admin' \? <View style=\{\{backgroundColor:'#fff'.*?\n        </View> : null\}\n        <Text style=\{styles.sectionTitle\}"
s, n = re.subn(pattern, "\n        <Text style={styles.sectionTitle}", s, count=1, flags=re.S)
if n != 1: raise SystemExit("Could not remove duplicate composer from Notifications")

old_nav = """                  } else if (k === 'notifications') {
                    runBusy(async () => { const rows = await getMyNotifications(); setNotificationRows(rows || []); go('notifications'); });
                  } else if (role === 'admin' && k === 'reports') {"""
new_nav = """                  } else if (k === 'messageCenter' && role === 'admin') {
                    go('messageCenter');
                  } else if (k === 'notifications') {
                    runBusy(async () => { const rows = await getMyNotifications(); setNotificationRows(rows || []); go('notifications'); });
                  } else if (role === 'admin' && k === 'reports') {"""
if old_nav not in s: raise SystemExit("Admin menu navigation anchor missing")
s = s.replace(old_nav, new_nav, 1)

old_view = """<View style={{ height:28, overflow:'hidden', justifyContent:'center', marginTop:4 }}><Animated.Text numberOfLines={1} style={{ color:'#E6F0F7', fontSize:13, fontWeight:'700', transform:[{ translateX:adTickerAnim.interpolate({ inputRange:[0,1], outputRange:[adTickerViewportWidth, -Math.max(adTickerContentWidth, 160)] }) }] }}>{ad.message}</Animated.Text></View>"""
new_view = """<View onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - adTickerViewportWidth) > 1) setAdTickerViewportWidth(width); }} style={{ height:30, overflow:'hidden', justifyContent:'center', marginTop:4 }}><Animated.Text numberOfLines={1} onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - adTickerContentWidth) > 1) setAdTickerContentWidth(width); }} style={{ color:'#E6F0F7', fontSize:13, fontWeight:'700', maxWidth:10000, alignSelf:'flex-start', transform:[{ translateX:adTickerAnim.interpolate({ inputRange:[0,1], outputRange:[adTickerViewportWidth, -Math.max(adTickerContentWidth, 160)] }) }] }}>{ad.message}</Animated.Text></View>"""
if old_view not in s: raise SystemExit("Advertisement ticker layout anchor missing")
s = s.replace(old_view, new_view, 1)

# Home advertisement layout correction: never render the empty blue title placeholder.
# Keep a real poster above the taxi hero and restore a compact message ticker below it.
start = s.find("return <View accessibilityLabel={lang === 'hi' ? 'सक्रिय विज्ञापन'")
if start < 0: raise SystemExit("Active advertisement card anchor missing")
end_marker = "</View>;\\n            })() : null}"
end = s.find(end_marker, start)
if end < 0: raise SystemExit("Active advertisement card end anchor missing")
block = s[start:end + len("</View>;")]
block = block.replace("return <View accessibilityLabel=", "return posterUrl ? <View accessibilityLabel=", 1)
block = block[:-len("</View>;")] + "</View> : null;"
s = s[:start] + block + s[end + len("</View>;"):]
poster_old = "const posterUrl = displayImage?.media_url || ad?.image_url;"
poster_new = "const posterUrl = ad?.image_url || displayImage?.media_url || mediaItems.find(item => item.media_url && String(item.mime_type || '').toLowerCase().startsWith('image/'))?.media_url || null;"
if poster_old not in s: raise SystemExit("Poster URL selection anchor missing")
s = s.replace(poster_old, poster_new, 1)

# Keep the existing bottom blue ticker visible when the ad feed is empty.
old_guard = "if (page !== 'home' || activeAds.length === 0 || bottomTickerContentWidth <= 0 || bottomTickerViewportWidth <= 0) return undefined;"
new_guard = "if (page !== 'home' || bottomTickerContentWidth <= 0 || bottomTickerViewportWidth <= 0) return undefined;"
if old_guard not in s: raise SystemExit("Bottom ticker animation guard missing")
s = s.replace(old_guard, new_guard, 1)
old_deps = "}, [page, activeAds.length, bottomTickerContentWidth, bottomTickerViewportWidth]);"
new_deps = "}, [page, bottomTickerContentWidth, bottomTickerViewportWidth]);"
if old_deps not in s: raise SystemExit("Bottom ticker animation dependencies missing")
s = s.replace(old_deps, new_deps, 1)
old_render = "{isHome && activeAds.length > 0 ? ("
if old_render not in s: raise SystemExit("Bottom ticker render condition missing")
s = s.replace(old_render, "{isHome ? (", 1)
old_text = "{(() => { const ad = activeAds[activeAdIndex % activeAds.length] || activeAds[0]; return ad ? `${ad.title || ''}${ad.message ? ` · ${ad.message}` : ''}     ` : ''; })()}"
new_text = "{(() => { const ad = activeAds.length ? (activeAds[activeAdIndex % activeAds.length] || activeAds[0]) : null; return ad ? `${ad.title || ''}${ad.message ? ` · ${ad.message}` : ''}     ` : (lang === 'hi' ? 'देवभूमि सफर की नवीनतम जानकारी और घोषणाएँ     ' : 'Devbhoomi Safar updates and announcements     '); })()}"
if old_text not in s: raise SystemExit("Bottom ticker text expression missing")
s = s.replace(old_text, new_text, 1)
old_top = "{!!ad?.message && <View style={{ height:28, overflow:'hidden', justifyContent:'center', marginTop:4 }}><Animated.Text numberOfLines={1} style={{ color:'#E6F0F7', fontSize:13, fontWeight:'700', transform:[{ translateX:adTickerAnim.interpolate({ inputRange:[0,1], outputRange:[adTickerViewportWidth, -Math.max(adTickerContentWidth, 160)] }) }] }}>{ad.message}</Animated.Text></View>}"
new_top = "{!!ad?.message && <View onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - adTickerViewportWidth) > 1) setAdTickerViewportWidth(width); }} style={{ height:30, overflow:'hidden', justifyContent:'center', marginTop:4 }}><Animated.Text numberOfLines={1} onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - adTickerContentWidth) > 1) setAdTickerContentWidth(width); }} style={{ color:'#E6F0F7', fontSize:13, fontWeight:'700', maxWidth:10000, alignSelf:'flex-start', transform:[{ translateX:adTickerAnim.interpolate({ inputRange:[0,1], outputRange:[adTickerViewportWidth, -Math.max(adTickerContentWidth, 160)] }) }] }}>{ad.message}</Animated.Text></View>}"
if old_top not in s: raise SystemExit("Top ad message ticker anchor missing")
s = s.replace(old_top, new_top, 1)
app.write_text(s, encoding="utf-8")

backend = p / "src" / "services" / "backend.js"
b = backend.read_text(encoding="utf-8")
start = b.index("export async function getActiveAdvertisements() {")
end = b.index("\nconst ADMIN_AD_FILE_TYPES", start)
replacement = """export async function getActiveAdvertisements() {
  const { data, error } = await supabase.functions.invoke('active-advertisement-feed', { method: 'GET' });
  if (error) throw new Error('विज्ञापन लोड नहीं हुए: ' + (error.message || 'Feed unavailable'));
  const rows = data?.advertisements;
  if (!Array.isArray(rows)) throw new Error('विज्ञापन सर्वर से सही सूची नहीं मिली।');
  return rows.map(row => ({
    ...row,
    media: Array.isArray(row.media) ? row.media : [],
    image_url: row.image_url || null
  }));
}
"""
b = b[:start] + replacement + b[end:]
backend.write_text(b, encoding="utf-8")

cfg["expo"]["android"]["versionCode"] = 292
(p / "app.json").write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

a = app.read_text(encoding="utf-8")
b = backend.read_text(encoding="utf-8")
assert cfg["expo"]["android"]["package"] == "com.devboomisafar.app"
assert cfg["expo"]["android"]["versionCode"] == 292
assert "messageCenter: 'मैसेज सेंटर / Message Center'" in a
assert "go('messageCenter')" in a
assert "messageCenter: ['partner_messaging']" in a
assert "if (page === 'messageCenter')" in a
assert "adminSendPartnerMessage(adminMessageAudience" in a
assert "active-advertisement-feed" in b
assert "setAdTickerContentWidth(width)" in a and "setAdTickerViewportWidth(width)" in a
assert "Admin Message Center" not in a[a.index("if (page === 'notifications')"):a.index("if (page === 'serviceControls')")]
print("v292 source checks passed")
