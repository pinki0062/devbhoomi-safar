// Approved artwork frame: 810 × 450, never change aspect ratio with device width.
export const AD_FRAME_ASPECT_RATIO=810/450;
export function adMediaFit(mediaWidth,mediaHeight,frameWidth=810,frameHeight=frameWidth/AD_FRAME_ASPECT_RATIO) {
 if(![mediaWidth,mediaHeight,frameWidth,frameHeight].every(n=>Number.isFinite(n)&&n>0))return null;
 const scale=Math.min(frameWidth/mediaWidth,frameHeight/mediaHeight);
 const width=mediaWidth*scale,height=mediaHeight*scale;
 return {width,height,left:(frameWidth-width)/2,top:(frameHeight-height)/2,
  widthPercent:width/frameWidth*100,heightPercent:height/frameHeight*100,
  leftPercent:(frameWidth-width)/2/frameWidth*100,topPercent:(frameHeight-height)/2/frameHeight*100,
  needsFill:(frameWidth-width)>0.5||(frameHeight-height)>0.5};
}
export function adPreviewItems(media=[],fallbackUri=null) {
 const items=media.map(item=>{
  const uri=item?.uri||item?.media_url;
  const mime=String(item?.mimeType||item?.mime_type||'').toLowerCase();
  const kind=item?.media_type==='video'||mime.startsWith('video/')||/\.(mp4|mov|webm|3gp)(?:[?#]|$)/i.test(item?.name||uri||'')?'video':
    item?.media_type==='image'||mime.startsWith('image/')||/\.(png|jpe?g|webp|gif|heic|heif)(?:[?#]|$)/i.test(item?.name||uri||'')||/^data:image\//i.test(uri||'')?'image':null;
  return uri&&kind?{uri,kind,label:item.name||item.fileName||''}:null;
 }).filter(Boolean);
 return Array.from(new Map((items.length?items:fallbackUri?[{uri:fallbackUri,kind:'image',label:''}]:[]).map(item=>[item.uri,item])).values());
}
