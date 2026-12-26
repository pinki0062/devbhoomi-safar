// Measured pixel distances (DP), independent of text language and source length.
export const TICKER_SPEED=42;
export const TICKER_GAP=36;
export function tickerMessages(messages,fallback=''){
 const list=(Array.isArray(messages)?messages:[messages]).map(v=>String(v??'').replace(/\r\n|\r|\n/g,' ')).filter(v=>v.trim().length>0);
 return list.length?list:[String(fallback).replace(/\r\n|\r|\n/g,' ')].filter(v=>v.trim().length>0);
}
export function tickerGeometry(widths,viewportWidth,gap=TICKER_GAP,speed=TICKER_SPEED){
 if(!widths.length||widths.some(w=>!Number.isFinite(w)||w<=0)||!Number.isFinite(viewportWidth)||viewportWidth<=0||gap<0||!Number.isFinite(speed)||speed<=0)return null;
 // Round up with tiny layout slack so glyphs cannot be cut by subpixel rounding.
 const items=widths.map(w=>Math.ceil(w)+2);
 const period=items.reduce((sum,w)=>sum+w+gap,0);
 // Track covers the viewport even at translation=-period, so reset is
 // visually identical. The last glyph in the first sequence is fully off-left.
 return {items,period,copies:Math.ceil(viewportWidth/period)+2,duration:Math.max(1,Math.round(period/speed*1000)),gap};
}
