import { focusedFieldScrollTarget } from './focusedFieldScroll.mjs';

// One scroll owner for Android's native adjustResize viewport. The controller
// keeps native measurements and scroll offsets in refs, never React form state.
export function createFocusedInputController({getScroll,requestFrame,cancelFrame,isKeyboardVisible=()=>false,onOverlayInset=()=>{}}) {
  const s={input:null,scroll:null,revision:0,frame:null,offset:0,height:0,fullHeight:0,contentHeight:0,keyboard:false,keyboardHeight:0,keyboardTop:null,overlayInset:0,resized:false,manual:false,closing:false};
  const setInset=value=>{
    const inset=Math.max(0,Math.ceil(Number.isFinite(value)?value:0));
    if(inset!==s.overlayInset){s.overlayInset=inset;onOverlayInset(inset);}
  };
  const invalidate=()=>{s.revision++;if(s.frame!==null){cancelFrame(s.frame);s.frame=null;}};
  const bindScroll=()=>{
    const scroll=getScroll();
    if(scroll!==s.scroll){invalidate();s.scroll=scroll;s.offset=0;s.height=0;s.fullHeight=0;s.contentHeight=0;s.resized=false;setInset(0);}
    return scroll;
  };
  const active=()=>!s.closing&&(s.keyboard||s.resized||isKeyboardVisible());
  const reveal=()=>{
    if(!s.input||s.manual)return;
    const scroll=bindScroll(),input=s.input;
    if(!scroll||!input)return;
    invalidate();const revision=s.revision;
    s.frame=requestFrame(()=>{
      s.frame=null;
      const viewport=scroll.getNativeScrollRef?.()||scroll;
      if(!viewport?.measureInWindow||!input.measureInWindow)return;
      const current=()=>s.revision===revision&&s.input===input&&s.scroll===scroll&&getScroll()===scroll&&!s.manual&&
        (typeof input.isFocused!=='function'||input.isFocused());
      viewport.measureInWindow((_x,y,_w,height)=>{
        if(!current()||!Number.isFinite(height)||height<=0)return;
        // Normally adjustResize has already reduced the actual native viewport.
        // If an IME overlays an unresized Android window, use its height once;
        // never subtract keyboard height a second time from a resized viewport.
        const resized=s.fullHeight>0&&s.fullHeight-height>40;
        // Native adjustResize is not a guarantee on edge-to-edge Android.
        // An actual IME top is authoritative even when chrome has changed the
        // full-height baseline; both measurements use window-relative dp.
        const visibleHeight=s.keyboard && Number.isFinite(s.keyboardTop)
          ? Math.min(height,Math.max(1,s.keyboardTop-y))
          : s.keyboard&&s.keyboardHeight>0&&!resized&&s.fullHeight>0
            ? Math.min(height,Math.max(1,s.fullHeight-s.keyboardHeight)) : height;
        const overlap=active()?Math.max(0,height-visibleHeight):0;
        // Overlay needs real additional native scroll range at the end of a
        // form. A clipped field otherwise remains behind IME even at max offset.
        setInset(overlap);
        input.measureInWindow((_ix,iy,_iw,ih)=>{
          if(!current())return;
          const offset=s.offset;
          let target=focusedFieldScrollTarget({inputY:iy,inputHeight:ih,viewportY:y,viewportHeight:visibleHeight,scrollY:offset});
          if(target===null)return;
          // Clamp only against the actual resized ScrollView; an overlay fallback
          // may need extra space and native scrolling will clamp its own range.
          if(s.contentHeight>0&&overlap===0)target=Math.min(target,Math.max(0,s.contentHeight-height));
          // For overlay, let native clamp while the inset is being applied.
          // onContentSizeChange remeasures with the newly available range.
          if(Math.abs(target-offset)<=1)return;
          scroll.scrollTo({y:target,animated:false});
          // onScroll reports the real offset (including native clamping).
        });
      });
    });
  };
  return {
    focus(input){
      if(!input)return;
      bindScroll();invalidate();s.input=input;s.manual=false;s.closing=false;
      // A tap or hardware focus gets a single minimal reveal; resize/show will
      // re-evaluate with fresh geometry, without a fixed delayed scroll.
      reveal();
    },
    blur(input){if(s.input===input){invalidate();s.input=null;}},
    onLayout(height){
      bindScroll();if(!Number.isFinite(height)||height<=0)return;
      const previous=s.height;s.height=height;
      if(!s.fullHeight||(!s.keyboard&&!s.resized&&height>s.fullHeight))s.fullHeight=height;
      if(previous>0&&height<previous-40){
        s.resized=true;s.closing=false;
        if(s.input&&!s.manual)reveal();
      }else if(previous>0&&height>previous+1){
        // Closing the keyboard expands the viewport. Do not restore a guessed
        // old offset or issue a scroll; let native clamp only if necessary.
        invalidate();
        if(s.keyboard && isKeyboardVisible()){
          // Chrome removal can grow the viewport to (or beyond) the original
          // full height while the IME still overlays it. Never infer a close
          // from layout alone when the keyboard is observably still open.
          s.closing=false;
          if(s.input&&!s.manual)reveal();
        }else if(height>=s.fullHeight-1){s.resized=false;s.fullHeight=height;s.closing=true;}
      }
    },
    onScroll(y,contentHeight){
      bindScroll();if(Number.isFinite(y))s.offset=Math.max(0,y);
      if(Number.isFinite(contentHeight)&&contentHeight>0)s.contentHeight=contentHeight;
    },
    onContentSizeChange(height){
      bindScroll();if(!Number.isFinite(height)||height<=0)return;
      s.contentHeight=height;
      if(active()&&s.input&&!s.manual)reveal();
    },
    onScrollBeginDrag(){s.manual=true;invalidate();},
    keyboardDidShow(height,screenY,windowTopInset=0){
      s.keyboard=true;s.closing=false;s.keyboardHeight=Number.isFinite(height)?height:0;
      // Android measureInWindow is relative to the visible window frame.
      // Keyboard screenY is screen-relative; subtract the top system inset
      // conservatively to keep the focused field above, not inside, the IME.
      s.keyboardTop=Number.isFinite(screenY)&&screenY>0
        ? Math.max(1,screenY-(Number.isFinite(windowTopInset)?Math.max(0,windowTopInset):0)) : null;
      if(s.input&&!s.manual)reveal();
    },
    keyboardDidHide(){s.keyboard=false;s.keyboardHeight=0;s.keyboardTop=null;s.resized=false;s.closing=true;s.manual=false;invalidate();setInset(0);},
    reset(){invalidate();s.input=null;s.keyboard=false;s.keyboardHeight=0;s.keyboardTop=null;s.resized=false;s.manual=false;s.closing=false;setInset(0);},
  };
}
