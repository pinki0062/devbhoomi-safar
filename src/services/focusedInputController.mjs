import { focusedFieldScrollTarget } from './focusedFieldScroll.mjs';

// One scroll owner for Android's native adjustResize viewport. The controller
// keeps native measurements and scroll offsets in refs, never React form state.
export function createFocusedInputController({getScroll,requestFrame,cancelFrame,isKeyboardVisible=()=>false}) {
  const s={input:null,scroll:null,revision:0,frame:null,offset:0,height:0,fullHeight:0,contentHeight:0,keyboard:false,keyboardHeight:0,resized:false,manual:false,closing:false};
  const invalidate=()=>{s.revision++;if(s.frame!==null){cancelFrame(s.frame);s.frame=null;}};
  const bindScroll=()=>{
    const scroll=getScroll();
    if(scroll!==s.scroll){invalidate();s.scroll=scroll;s.offset=0;s.height=0;s.fullHeight=0;s.contentHeight=0;s.resized=false;}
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
        const visibleHeight=s.keyboard&&s.keyboardHeight>0&&!resized&&s.fullHeight>0
          ? Math.min(height,Math.max(1,s.fullHeight-s.keyboardHeight)) : height;
        input.measureInWindow((_ix,iy,_iw,ih)=>{
          if(!current())return;
          const offset=s.offset;
          let target=focusedFieldScrollTarget({inputY:iy,inputHeight:ih,viewportY:y,viewportHeight:visibleHeight,scrollY:offset});
          if(target===null)return;
          // Clamp only against the actual resized ScrollView; an overlay fallback
          // may need extra space and native scrolling will clamp its own range.
          if(s.contentHeight>0)target=Math.min(target,Math.max(0,s.contentHeight-height));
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
        if(height>=s.fullHeight-1){s.resized=false;s.fullHeight=height;s.closing=true;}
        else if(s.keyboard && s.input && !s.manual){
          // Bottom chrome can be removed after keyboardDidShow; this grows the
          // still-resized viewport without closing the IME. Re-measure once.
          s.closing=false;reveal();
        }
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
    keyboardDidShow(height){
      s.keyboard=true;s.closing=false;s.keyboardHeight=Number.isFinite(height)?height:0;
      if(s.input&&!s.manual)reveal();
    },
    keyboardDidHide(){s.keyboard=false;s.keyboardHeight=0;s.resized=false;s.closing=true;s.manual=false;invalidate();},
    reset(){invalidate();s.input=null;s.keyboard=false;s.keyboardHeight=0;s.resized=false;s.manual=false;s.closing=false;},
  };
}
