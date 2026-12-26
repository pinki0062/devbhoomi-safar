// Advertisement picker selection is local state; duration and binary checks run at Save.
export function adAssetKind(asset) {
  const name = String(asset?.name || asset?.fileName || asset?.uri || '').toLowerCase().split(/[?#]/)[0];
  const mime = String(asset?.mimeType || asset?.type || '').toLowerCase();
  if (/\.(mp4|mov|webm|3gp|m4v)$/.test(name) || mime.startsWith('video/')) return 'video';
  if (/\.(jpg|jpeg|png|webp|heic|heif|bmp|gif)$/.test(name) || mime.startsWith('image/')) return 'image';
  return 'other';
}

export function mergeAdPickerSelection(previous, picked, { limit, visualOnly = false }) {
  if (picked?.canceled) return null;
  if (!Array.isArray(picked?.assets) || !picked.assets.length) throw new Error('कोई फाइल नहीं मिली। कृपया दोबारा फोटो या वीडियो चुनें।');
  if (picked.assets.some(asset => typeof asset?.uri !== 'string' || !asset.uri.trim())) throw new Error('चुनी गई फाइल पढ़ी नहीं जा सकी। कृपया दोबारा चुनें।');
  if (visualOnly && picked.assets.some(asset => adAssetKind(asset) === 'other')) throw new Error('Poster में केवल समर्थित फोटो या वीडियो चुनें।');
  const combined = new Map((previous || []).map(asset => [asset.uri, asset]));
  for (const asset of picked.assets) combined.set(asset.uri, asset);
  if (combined.size > limit) throw new Error(`अधिकतम ${limit} फाइलें चुन सकते हैं। कुछ फाइलें हटाकर दोबारा चुनें।`);
  const assets = [...combined.values()];
  return { assets, firstImage: assets.find(asset => adAssetKind(asset) === 'image') || null };
}
