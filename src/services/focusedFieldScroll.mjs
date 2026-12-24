// Minimal scroll only when the focused input lies outside the actual visible viewport.
// All coordinates must be measured in the same window, in device-independent pixels.
export function focusedFieldScrollTarget({inputY,inputHeight,viewportY,viewportHeight,scrollY,padding=12}) {
  if (![inputY,inputHeight,viewportY,viewportHeight,scrollY,padding].every(Number.isFinite) ||
      inputHeight<=0 || viewportHeight<=0 || padding<0 || scrollY<0) return null;
  const gap=Math.min(padding,Math.max(0,(viewportHeight-1)/2));
  const top=viewportY+gap, bottom=viewportY+viewportHeight-gap;
  const inputBottom=inputY+inputHeight;
  let delta=0;
  if (inputHeight>bottom-top) {
    // A tall multiline field cannot fit in full. Keep a visible part anchored;
    // do not oscillate between its top and bottom. Reveal it if entirely hidden.
    if (inputY>=bottom) delta=inputY-top;
    else if (inputBottom<=top) delta=inputBottom-bottom;
  } else if (inputY<top) delta=inputY-top;
  else if (inputBottom>bottom) delta=inputBottom-bottom;
  const target=Math.max(0,scrollY+delta);
  return Math.abs(target-scrollY)>1 ? target : null;
}
