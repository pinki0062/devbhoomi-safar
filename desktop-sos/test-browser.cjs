// Headless browser exercise only. Never logs into hosted staging, plays a
// real SOS or calls 112. Audio playback is stubbed, not a hardware sound test.
const assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_CORE_PATH||'playwright');
(async()=>{
 const browser=await chromium.launch({headless:true,executablePath:process.env.CHROME_BIN||undefined,args:['--no-sandbox','--mute-audio']});
 try{
 const page=await browser.newPage({viewport:{width:1440,height:900}});const errors=[],outbound=[];
 const root='http://127.0.0.1:8766/';
 page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(!r.url().startsWith(root))outbound.push(new URL(r.url()).origin)});
 await page.route('**/*',async route=>{if(!route.request().url().startsWith(root))await route.abort();else await route.continue();});
 await page.addInitScript(()=>{window.testPlayCount=0;HTMLMediaElement.prototype.play=function(){window.testPlayCount++;return Promise.resolve()};});
 await page.goto(root+'?demo=1');
 if(process.env.REQUIRE_VENDOR==='true')assert.equal(await page.evaluate(()=>typeof window.supabase?.createClient),'function');
 await page.getByRole('button',{name:'Sound Test',exact:true}).click();
 await page.getByRole('button',{name:'बीप सुनाई दी · Start Duty'}).click();
 await page.waitForFunction(()=>document.getElementById('connection').textContent==='SERVER VERIFIED');
 assert.equal(await page.locator('#openCount').textContent(),'0');
 await page.getByRole('button',{name:'Demo SOS बनाएँ'}).click();
 await page.waitForFunction(()=>document.getElementById('openCount').textContent==='1');
 assert.equal(await page.locator('#alarmPanel').evaluate(e=>e.classList.contains('urgent')),true);
 await page.waitForFunction(()=>window.testPlayCount>=2);
 if(process.env.DESKTOP_SCREENSHOT)await page.screenshot({path:process.env.DESKTOP_SCREENSHOT});
 await page.getByRole('button',{name:'केवल इस console की आवाज बंद करें'}).click();
 assert.equal(await page.locator('#openCount').textContent(),'1');
 assert.equal(await page.locator('#silenceLocal').isDisabled(),true);
 await page.getByRole('button',{name:'Demo SOS बनाएँ'}).click();
 await page.waitForFunction(()=>document.getElementById('openCount').textContent==='2'&&!document.getElementById('silenceLocal').disabled);
 await page.getByRole('button',{name:'Demo SOS स्वीकार करें'}).click();
 await page.getByRole('button',{name:'Demo SOS स्वीकार करें'}).click();
 await page.waitForFunction(()=>document.getElementById('openCount').textContent==='0');
 assert.equal(await page.locator('#alarmPanel').evaluate(e=>e.classList.contains('urgent')),false);
 for(const width of [320,360,390,768,1024,1440]){
   await page.setViewportSize({width,height:844});
   for(const size of [16,24,32]){
     await page.evaluate(n=>document.documentElement.style.fontSize=n+'px',size);
     await page.evaluate(()=>{document.getElementById('soundMessage').textContent='लंबा हिंदी विवरण — long English emergency warning and identifier TEST-ABCDEFGHIJKLMN0123456789'.repeat(3);});
     assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),true,'No overflow at '+width+'px '+size+'px');
     assert.equal(await page.evaluate(()=>Array.from(document.querySelectorAll('button:not([hidden]),input:not([hidden])')).filter(e=>e.getClientRects().length).every(e=>{const r=e.getBoundingClientRect();return r.left>=-1&&r.right<=innerWidth+1;})),true);
   }
 }
 assert.deepEqual(errors,[]);assert.deepEqual(outbound,[]);
 console.log('PASS: desktop simulated sound test, duty, red alarm, acknowledgement, responsive layout, zero hosted network requests');
 }finally{await browser.close()}
})().catch(e=>{console.error(e.message);process.exit(1)});
