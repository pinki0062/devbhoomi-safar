import { friendlyError } from './userFacingErrors.mjs';
export const MAX_PHOTO_BYTES = 10 * 1024 * 1024;
export const MAX_SOURCE_PHOTO_BYTES = 40 * 1024 * 1024;
const eq = (bytes, offset, pattern) => pattern.every((part, index) => bytes[offset+index]===part);
export function identifyPhoto(buffer) {
  const bytes = new Uint8Array(buffer);
  if (bytes.length >= 4 && eq(bytes,0,[255,216,255])) return { extension:'jpg',contentType:'image/jpeg' };
  if (bytes.length >= 24 && eq(bytes,0,[137,80,78,71,13,10,26,10]) && eq(bytes,12,[73,72,68,82])) return { extension:'png',contentType:'image/png' };
  if (bytes.length >= 20 && eq(bytes,0,[82,73,70,70]) && eq(bytes,8,[87,69,66,80]) &&
      [[86,80,56,32],[86,80,56,76],[86,80,56,88]].some(v=>eq(bytes,12,v))) return { extension:'webp',contentType:'image/webp' };
  throw friendlyError('photo_format');
}
export function photoResizePlan(width,height,bytes) {
  const w=Number(width),h=Number(height),longest=Math.max(w,h);
  const known=Number.isFinite(longest)&&w>0&&h>0;
  if (known && longest<=1800 && bytes<=2*1024*1024) return null;
  return known && longest>1800 ? (w>=h?{width:1800}:{height:1800}) : {};
}
export function makePhotoUploadKey() {
  const bytes = new Uint8Array(16);
  globalThis.crypto.getRandomValues(bytes);
  return Array.from(bytes,b=>b.toString(16).padStart(2,'0')).join('');
}
