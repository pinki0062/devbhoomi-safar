import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {tickerGeometry,tickerMessages,TICKER_SPEED,TICKER_GAP} from '../src/ui/tickerGeometry.mjs';
test('single line preserves every sentence and Unicode; only newlines become spaces',()=>{
 const original='नमस्ते!  उत्तराखंड\nBook ₹500 — 2 seats + GST ✨';
 assert.deepEqual(tickerMessages([original,'  दूसरा संदेश।  ']),['नमस्ते!  उत्तराखंड Book ₹500 — 2 seats + GST ✨','  दूसरा संदेश।  ']);
});
test('short, long and very long rendered text loops at constant speed on multiple screen widths',()=>{
 for(const viewport of [200,320,360,412,540,800,1280])for(const widths of [[12],[80,150],[280,920,500],[25000,51000]]){
   const g=tickerGeometry(widths,viewport);
   assert.equal(g.period,g.items.reduce((a,b)=>a+b+TICKER_GAP,0));
   assert.ok(g.copies*g.period>=g.period+viewport);
   assert.ok(Math.abs(g.period/g.duration*1000-TICKER_SPEED)<0.15,'linear and same DP/sec');
   assert.ok(g.items.every((w,i)=>w>=widths[i]));
   assert.equal(g.duration, tickerGeometry(widths,320).duration, 'viewport resize changes copies not speed/phase');
 }
 assert.equal(tickerGeometry([0],320),null);assert.equal(tickerGeometry([100],0),null);
});
test('Home and Admin use measured ticker without fixed max width, wrap or timed sentence restart',()=>{
 const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
 const ticker=readFileSync(new URL('../src/ui/ScrollingTicker.js',import.meta.url),'utf8');
 for(const id of ['platform-ad-ticker','partner-ad-ticker','poster-caption-ticker','admin-platform-ticker-preview','admin-partner-ticker-preview'])assert.match(app,new RegExp(id));
 assert.doesNotMatch(app,/setPlatformAdIndex|setPartnerAdIndex|adTickerAnim/);
 assert.match(ticker,/horizontal scrollEnabled=\{reduceMotion\}/);
 assert.match(ticker,/event.nativeEvent.layout/);
 assert.match(ticker,/easing:Easing.linear/);
 assert.match(ticker,/latest.current!==active/);
 assert.match(ticker,/toValue:-period/);
 assert.doesNotMatch(ticker,/maxWidth|setInterval/);
 assert.match(app,/setPosterAdIndex\(index => \(index \+ 1\) % slideCount\), 20000/);
});
