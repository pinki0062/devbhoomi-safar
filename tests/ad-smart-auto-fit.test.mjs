import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {AD_FRAME_ASPECT_RATIO,adMediaFit,adPreviewItems} from '../src/services/adMediaFit.mjs';
test('810x450 media fills the entire frame even when source resolution is tiny',()=>{
 assert.equal(AD_FRAME_ASPECT_RATIO,1.8);
 for(const width of [240,320,360,412,540,810])for(const [w,h] of [[81,45],[810,450],[3240,1800]]){
  const fit=adMediaFit(w,h,width);
  assert.ok(Math.abs(fit.width-width)<1e-8);
  assert.ok(Math.abs(fit.height-width/1.8)<1e-8);
  assert.equal(fit.needsFill,false);
  assert.ok(Math.abs(fit.left)<1e-8&&Math.abs(fit.top)<1e-8);
 }
});
test('portrait square ultrawide and landscape reach a frame edge, preserve every pixel proportion and never overflow',()=>{
 for(const width of [240,320,360,412,540,810])for(const [w,h] of [[100,100],[1080,1920],[512,288],[1920,1080],[3000,400],[120,240]]){
  const fit=adMediaFit(w,h,width);
  assert.ok(fit.width<=width+1e-8&&fit.height<=width/1.8+1e-8);
  assert.ok(Math.abs(fit.width/fit.height-w/h)<1e-8);
  assert.ok(Math.abs(fit.width-width)<1e-8||Math.abs(fit.height-width/1.8)<1e-8,'largest contained size');
  assert.ok(Math.abs(2*fit.left+fit.width-width)<1e-8);
  assert.ok(Math.abs(2*fit.top+fit.height-width/1.8)<1e-8);
  assert.ok(fit.needsFill);
 }
 assert.equal(adMediaFit(0,120),null);assert.equal(adMediaFit(NaN,120),null);
});
test('preview normalizes selected GIF/image/video and published media; excludes nonvisual items',()=>{
 assert.deepEqual(adPreviewItems([{uri:'qa.gif',mimeType:'image/gif'},{uri:'qa.mp4',mimeType:'video/mp4'},{uri:'qa.pdf',mimeType:'application/pdf'}]).map(x=>x.kind),['image','video']);
 assert.deepEqual(adPreviewItems([{media_url:'video-path',media_type:'video'},{media_url:'image-path',media_type:'image'}]).map(x=>x.kind),['video','image']);
 assert.equal(adPreviewItems([], 'existing-poster').length,1);
});
test('shared public and Admin frame has no inner padding, original foreground contain, only decorative background cover',()=>{
 const media=readFileSync(new URL('../src/services/AdvertisementMedia.js',import.meta.url),'utf8');
 const app=readFileSync(new URL('../App.js',import.meta.url),'utf8');
 assert.match(media,/frame:\{width:'100%',aspectRatio:AD_FRAME_ASPECT_RATIO,overflow:'hidden'/);
 assert.doesNotMatch(media,/frame:\{[^}]*padding/);
 assert.match(media,/advertisement-foreground-image[^\n]*contentFit="contain"/);
 assert.match(media,/advertisement-foreground-video[^\n]*contentFit="contain"/);
 assert.match(media,/contentFit="cover" blurRadius=\{24\} autoplay=\{false\}/);
 assert.match(media,/generateThumbnailsAsync\(0,\{maxWidth:320,maxHeight:180\}\)/);
 assert.match(media,/const CACHE_LIMIT=8/);
 assert.match(media,/AdvertisementPreview\(/);
 assert.match(app,/AdvertisementPreview items=\{adPreviewItems\(selectedAdMedia\)\}/);
 assert.match(app,/AdvertisementImage key=/);
 assert.match(app,/AdvertisementVideo key=/);
 assert.match(app,/muted=\{adMuted \|\| Boolean\(localEmergency\.active\)\}/);
 assert.match(media,/instance\.loop=false/);assert.match(media,/nativeControls allowsFullscreen/);
 assert.match(media,/player\.muted=muted/);
});
