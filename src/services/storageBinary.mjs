import { identifyPhoto } from './photoBinary.mjs';
import { friendlyError } from './userFacingErrors.mjs';
const bytesOf = data => new Uint8Array(data);
const ascii = (bytes, offset, n) => String.fromCharCode(...bytes.slice(offset, offset+n));
export function checkedBinary(data, maxBytes) {
  if (!(data instanceof ArrayBuffer) || !data.byteLength) throw friendlyError('photo_read');
  if (data.byteLength > maxBytes) throw friendlyError('photo_large');
  return data;
}
export function identifyDocument(data, {photoOnly=false}={}) {
  const bytes=bytesOf(data);
  if (!photoOnly && ascii(bytes,0,5)==='%PDF-') return {extension:'pdf',contentType:'application/pdf'};
  return identifyPhoto(data);
}
// Chat/ad extensions need an explicit, verified format; a generic MIME from Android must not win.
export function matchesFileSignature(data, ext) {
  const b=bytesOf(data), str=(o,n)=>ascii(b,o,n), starts=(...a)=>a.every((v,i)=>b[i]===v);
  if (['jpg','jpeg','png','webp'].includes(ext)) { try { return identifyPhoto(data).extension===(ext==='jpeg'?'jpg':ext); } catch { return false; } }
  if (ext==='gif') return ['GIF87a','GIF89a'].includes(str(0,6));
  if (ext==='bmp') return str(0,2)==='BM';
  if (['heic','heif','mp4','m4v','mov','m4a','3gp'].includes(ext)) return str(4,4)==='ftyp';
  if (ext==='webm') return starts(0x1a,0x45,0xdf,0xa3);
  if (ext==='pdf') return str(0,5)==='%PDF-';
  if (ext==='doc') return starts(0xd0,0xcf,0x11,0xe0,0xa1,0xb1,0x1a,0xe1);
  if (ext==='docx') return starts(0x50,0x4b,0x03,0x04);
  if (ext==='wav') return str(0,4)==='RIFF'&&str(8,4)==='WAVE';
  if (ext==='mp3') return str(0,3)==='ID3'||(b.length>=2&&b[0]===0xff&&(b[1]&0xe0)===0xe0);
  if (ext==='txt') return b.length>0 && !b.some(v=>v===0);
  return false;
}
export const BINARY_UPLOAD_BUCKETS = ['driver-documents','hotel-documents','hotel-images','parcel-private','hotel-chat-private','tour-package-images','advertisement-images'];
export function isNativeStorageUpload(url, base, init) {
  if (typeof url !== 'string' || init?.method !== 'POST' || !(init.body instanceof ArrayBuffer)) return false;
  return BINARY_UPLOAD_BUCKETS.some(bucket=>url.startsWith(base+'/storage/v1/object/'+bucket+'/'));
}

// AI advert generation already returns a PNG data URI. Decode only that bounded format.
export function decodeGeneratedPng(uri,maxBytes) {
  const prefix='data:image/png;base64,';
  if(typeof uri!=='string'||!uri.startsWith(prefix)) throw friendlyError('photo_format');
  const encoded=uri.slice(prefix.length);
  if(encoded.length>Math.ceil(maxBytes/3)*4) throw friendlyError('photo_large');
  if(!/^[A-Za-z0-9+/]+={0,2}$/.test(encoded)||encoded.length%4!==0) throw friendlyError('photo_format');
  const binary=globalThis.atob(encoded);
  const result=Uint8Array.from(binary,c=>c.charCodeAt(0)).buffer;
  checkedBinary(result,maxBytes);
  if(identifyPhoto(result).extension!=='png') throw friendlyError('photo_format');
  return result;
}
