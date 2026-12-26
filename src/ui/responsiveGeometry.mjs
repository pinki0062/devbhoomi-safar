// Pure layout decisions. Widths are effective content widths in DP; font scale
// increases the minimum readable cell width, never scales user text down.
export function shouldStackRow(width,fontScale=1,count=2,minCellWidth=132,gap=8){
 if(!Number.isFinite(width)||width<=0)return true;
 const scale=Math.max(1,Number.isFinite(fontScale)?fontScale:1);
 return count>1 && width-gap*(count-1)<count*minCellWidth*scale;
}
export function responsiveColumnWidth(windowWidth,fontScale=1,maxColumns=3){
 const available=Math.max(1,Math.min(Number(windowWidth)||320,980)-24);
 const scale=Math.max(1,Number(fontScale)||1);
 const count=Math.max(1,Math.min(maxColumns,Math.floor((available+10)/(145*scale+10))));
 return count===1?'100%':count===2?'48%':'31.5%';
}
export function responsiveMapHeight(width){return Math.round(Math.max(190,Math.min(380,(Number(width)||320)*.55)));}
export function responsiveChatHeight(height){return Math.round(Math.max(160,Math.min(360,(Number(height)||640)*.42)));}
