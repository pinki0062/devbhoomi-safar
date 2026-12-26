import { File } from 'expo-file-system';
import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import { fetch as nativeFetch } from 'expo/fetch';
import { identifyPhoto, photoResizePlan, MAX_PHOTO_BYTES, MAX_SOURCE_PHOTO_BYTES } from './photoBinary.mjs';
import { friendlyError } from './userFacingErrors.mjs';

async function readPhoto(uri) {
  let buffer;
  try {
    const file = new File(uri);
    if (file.size > MAX_SOURCE_PHOTO_BYTES) throw friendlyError('photo_large');
    buffer = await file.arrayBuffer();
  } catch (error) {
    if (error?.publicCode) throw error;
    try {
      const response = await nativeFetch(uri);
      if (!response.ok) throw friendlyError('photo_read');
      const length=Number(response.headers.get('content-length')||0);
      if (length>MAX_SOURCE_PHOTO_BYTES) throw friendlyError('photo_large');
      buffer = await response.arrayBuffer();
    } catch (failure) {
      if (failure?.publicCode) throw failure;
      throw friendlyError('photo_read');
    }
  }
  if (!buffer?.byteLength) throw friendlyError('photo_read');
  if (buffer.byteLength > MAX_SOURCE_PHOTO_BYTES) throw friendlyError('photo_large');
  return buffer;
}
export async function prepareHotelPhoto({uri,width,height,fileSize,onProgress=()=>{}}) {
  if (!uri) throw friendlyError('photo_select');
  if (Number(fileSize)>MAX_SOURCE_PHOTO_BYTES) throw friendlyError('photo_large');
  onProgress('preparing');
  let buffer=await readPhoto(uri);
  let format=identifyPhoto(buffer);
  const plan=photoResizePlan(width,height,buffer.byteLength);
  if (plan!==null) {
    let context, rendered, resized, tempUri;
    try {
      context=ImageManipulator.manipulate(uri);
      if (Object.keys(plan).length) context.resize(plan);
      rendered=await context.renderAsync();
      if (Math.max(rendered.width,rendered.height)>1800) {
        resized=ImageManipulator.manipulate(rendered);
        resized.resize(rendered.width>=rendered.height?{width:1800}:{height:1800});
        const next=await resized.renderAsync();
        rendered.release?.();
        rendered=next;
      }
      const compressed=await rendered.saveAsync({format:SaveFormat.JPEG,compress:0.78});
      tempUri=compressed.uri;
      buffer=await readPhoto(tempUri);
      format=identifyPhoto(buffer);
    } catch (error) {
      if (error?.publicCode) throw error;
      if (__DEV__) console.log('Hotel photo preparation:',error);
      throw friendlyError('photo_read');
    } finally {
      rendered?.release?.(); resized?.release?.(); context?.release?.();
      if (tempUri && tempUri!==uri) { try { new File(tempUri).delete(); } catch {} }
    }
  }
  if (buffer.byteLength>MAX_PHOTO_BYTES) throw friendlyError('photo_large');
  return {buffer,...format};
}
