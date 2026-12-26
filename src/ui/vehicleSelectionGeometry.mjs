// Layout only; category eligibility and fares never depend on these measurements.
export function vehicleGridGeometry(contentWidth,fontScale=1){
 const width=Math.max(1,Math.floor(Number(contentWidth)||1));
 const scale=Math.max(1,Number(fontScale)||1);
 const gap=8;
 const columns=width>=2*136*scale+gap?2:1;
 return {width,gap,columns,cellWidth:columns===2?Math.floor((width-gap)/2):width};
}
export function vehicleCardGeometry(cardWidth,fontScale=1,fullWidth=false){
 const width=Math.max(1,Math.floor(Number(cardWidth)||1));
 const scale=Math.max(1,Number(fontScale)||1);
 const inner=Math.max(1,width-18);
 const horizontal=width >= (fullWidth?235:156)*scale;
 const artWidth=Math.max(1,Math.min(horizontal?Math.floor(inner*.46):inner,fullWidth?176:116));
 return {horizontal,artWidth,artHeight:Math.max(1,Math.round(artWidth*.72))};
}
