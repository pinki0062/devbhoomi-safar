import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {shouldStackRow,responsiveColumnWidth,responsiveMapHeight,responsiveChatHeight} from '../src/ui/responsiveGeometry.mjs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('narrow mobile and enlarged system font stack columns without changing font scaling',()=>{
 assert.equal(shouldStackRow(270,1,2,132),true);
 assert.equal(shouldStackRow(360,1,2,132),false);
 assert.equal(shouldStackRow(360,1.5,2,132),true);
 assert.equal(shouldStackRow(980,2,3,132),false);
 for(const width of [280,320,360,412,540,768,1024,1440])for(const scale of [1,1.3,1.6,2,2.5]){
  const c=responsiveColumnWidth(width,scale);
  assert.ok(['100%','48%','31.5%'].includes(c));
  const map=responsiveMapHeight(width);assert.ok(map>=190&&map<=380);
  assert.ok(responsiveChatHeight(width)>=160&&responsiveChatHeight(width)<=360);
 }
 assert.equal(responsiveColumnWidth(320,2),'100%');
 assert.equal(responsiveColumnWidth(980,1),'31.5%');
});
test('root safe-area protects header and footer with explicit four edges and flexible scroll sibling',()=>{
 const app=read('App.js'),theme=read('src/ui/premiumTravelTheme.js');
 assert.match(app,/react-native-safe-area-context/);
 assert.match(app,/<SafeAreaProvider initialMetrics=\{initialWindowMetrics\}>/);
 assert.match(app,/<SafeAreaView style=\{styles.safe\} mode="padding" edges=\{\['top','bottom','left','right'\]\}>/);
 assert.match(app,/style=\{\[premiumLayout.mainColumn,\{flex:1,minHeight:0\}\]\}/);
 const header=app.indexOf('<View testID="dsafar-header" style={[styles.topBar');
 const main=app.indexOf('<ScrollView key={page');
 const close=app.indexOf('</ScrollView>',app.indexOf('title={t.back}'));
 const tabs=app.indexOf('<View testID="dsafar-bottom-tabs" style={premiumLayout.bottomNav}>',close);
 const footer=app.indexOf('DEVBHOOMI SAFAR · Uttarakhand',tabs);
 assert.ok(header>=0&&main>header&&close>main&&tabs>close&&footer>tabs);
 assert.match(theme,/bottomNav: \{ flexShrink:0/);
 assert.match(theme,/footer:\{flexShrink:0/);
 assert.doesNotMatch(app,/numberOfLines=\{2\}/);
 assert.match(app,/isAndroid|stableAndroidKeyboard/);
});
test('ordinary fields and text wrap, only ticker is explicitly single line; responsive rows reuse stable child keys',()=>{
 const app=read('App.js'),components=read('src/ui/ResponsivePrimitives.js'),input=read('src/services/DriverFocusedInput.js'),ticker=read('src/ui/ScrollingTicker.js');
 assert.match(app,/ResponsiveText as Text,ResponsiveRow/);
 assert.ok((app.match(/<ResponsiveRow\b/g)||[]).length>=40);
 assert.match(components,/shouldStackRow\(width/);
 assert.match(components,/flexDirection:'column'/);
 assert.match(components,/minWidth:0,maxWidth:'100%'/);
 assert.match(input,/minWidth:0,maxWidth:'100%'/);
 assert.doesNotMatch(components,/allowFontScaling[:=]\s*false|numberOfLines/);
 assert.match(ticker,/numberOfLines:1/);
 assert.match(app,/responsiveColumnWidth\(windowWidth,fontScale\)/);
 assert.match(app,/responsiveChatHeight\(windowHeight\)/);
});
test('premium white/navy/sky/orange, Dashboard menu and role permission logic stayed intact; full vehicle assets',()=>{
 const app=read('App.js'),theme=read('src/ui/premiumTravelTheme.js'),vehicle=read('src/ui/VehicleSelectionCard.js');
 assert.match(app,/const styles = premiumTravelStyles/);
 assert.match(theme,/background: '#FFFFFF'/);
 assert.match(app,/ADMIN_MENU_GROUPS.find/);assert.match(app,/adminMenuAllowed/);
 assert.match(app,/getPlatformServiceSettings/);
 assert.match(vehicle,/resizeMode="contain"/);
 assert.match(vehicle,/समूह यात्रा के लिए/);
 assert.doesNotMatch(vehicle,/8.?10|seats|seat count/);
 assert.match(vehicle,/vehicleArt\[value\]/);assert.doesNotMatch(app,/assets\/vehicle3d\//);
});
test('Android IME temporarily frees fixed bottom chrome while keeping the same main ScrollView and safe area',()=>{
 const app=read('App.js'),focus=read('src/services/DriverFocusedInput.js');
 assert.match(app,/isHome && !inputFocus\.keyboardOpen && \(/);
 assert.match(app,/!inputFocus\.keyboardOpen && <View testID="dsafar-footer"/);
 assert.match(focus,/setKeyboardOpen\(true\)/);
 assert.match(focus,/setKeyboardOpen\(false\)/);
 assert.match(app,/key=\{page === 'declaration' \?/);
 assert.match(app,/edges=\{\['top','bottom','left','right'\]\}/);
});
