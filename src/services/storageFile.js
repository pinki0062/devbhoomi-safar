import { File } from 'expo-file-system';
import { fetch as nativeFetch } from 'expo/fetch';
import { checkedBinary } from './storageBinary.mjs';
import { friendlyError } from './userFacingErrors.mjs';
// Use native file reads; never relabel a text response as a photo or document.
export async function readStorageFile(uri, maxBytes, declaredSize) {
  if (typeof uri !== 'string' || !/^(?:file|content):\/\//i.test(uri)) throw friendlyError('photo_read');
  if (Number(declaredSize)>maxBytes) throw friendlyError('photo_large');
  try {
    const file=new File(uri);
    if (Number(file.size)>maxBytes) throw friendlyError('photo_large');
    return checkedBinary(await file.arrayBuffer(),maxBytes);
  } catch(error) {
    if (error?.publicCode==='photo_large') throw error;
    try {
      const res=await nativeFetch(uri);
      if (!res.ok) throw friendlyError('photo_read');
      if(Number(res.headers.get('content-length')||0)>maxBytes) throw friendlyError('photo_large');
      return checkedBinary(await res.arrayBuffer(),maxBytes);
    } catch(failure) {
      if(failure?.publicCode) throw failure;
      throw friendlyError('photo_read');
    }
  }
}
