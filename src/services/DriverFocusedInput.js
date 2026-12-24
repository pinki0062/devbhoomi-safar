import React, {createContext,forwardRef,useCallback,useContext,useEffect,useMemo,useRef} from 'react';
import {Keyboard,Text,View,TextInput as NativeTextInput} from 'react-native';
import {FORM_HINT_COLOR} from './formGuidance.mjs';
import {focusedFieldScrollTarget} from './focusedFieldScroll.mjs';

// A module-level wrapper maintains the same component identity across every
// keystroke. Outside Android Driver mode it retains native focus behavior.
// Shared form hints never become input values, and multiline text starts at the top.
export const DriverFocusContext=createContext(null);
export const DriverFocusedInput=forwardRef(function DriverFocusedInput({onFocus,onBlur,fieldTitle,placeholderTextColor,accessibilityLabel,...props},forwardedRef){
  const controller=useContext(DriverFocusContext);
  const inputRef=useRef(null);
  const attach=useCallback(node=>{
    inputRef.current=node;
    if(typeof forwardedRef==='function')forwardedRef(node);
    else if(forwardedRef)forwardedRef.current=node;
  },[forwardedRef]);
  const input=<NativeTextInput {...props} ref={attach}
    placeholderTextColor={placeholderTextColor || FORM_HINT_COLOR}
    accessibilityLabel={accessibilityLabel || fieldTitle || props.placeholder}
    style={[props.style,props.multiline?{textAlignVertical:'top'}:null]}
    onFocus={controller ? event=>{controller.focus(inputRef.current);onFocus?.(event);} : onFocus}
    onBlur={controller ? event=>{controller.blur(inputRef.current);onBlur?.(event);} : onBlur}/>;
  return fieldTitle ? <View style={{marginBottom:8}}>
    <Text style={{fontSize:14,fontWeight:'bold',marginBottom:6,color:'#112C43'}}>{fieldTitle}</Text>
    {input}
  </View> : input;
});

export function useDriverFocusController(scrollRef,enabled,page){
  const state=useRef({input:null,revision:0,frame:null,height:0,keyboard:false,resized:false});
  const invalidate=useCallback(()=>{
    const s=state.current;
    s.revision++;
    if(s.frame!==null){cancelAnimationFrame(s.frame);s.frame=null;}
  },[]);
  const reveal=useCallback(()=>{
    if(!enabled||!state.current.input)return;
    invalidate();
    const s=state.current;
    const input=s.input, revision=s.revision;
    // Wait for layout to commit. New focus, blur, navigation, or a newer
    // resize invalidates this work before it can move a different field.
    s.frame=requestAnimationFrame(()=>{
      s.frame=null;
      const scroll=scrollRef.current;
      const viewport=scroll?.getNativeScrollRef?.();
      const content=scroll?.getInnerViewRef?.();
      if(!viewport?.measureInWindow||!content?.measureInWindow||!input?.measureInWindow)return;
      const current=()=>state.current.revision===revision&&state.current.input===input&&scrollRef.current===scroll;
      viewport.measureInWindow((_vx,vy,_vw,vh)=>{
        if(!current())return;
        content.measureInWindow((_cx,cy,_cw,ch)=>{
          if(!current()||!Number.isFinite(cy)||!(ch>0))return;
          // Measure the actual content origin, not a guessed/stale JS scroll
          // offset (especially when entering Driver from a previously scrolled page).
          const measuredScroll=Math.max(0,vy-cy);
          input.measureInWindow((_ix,iy,_iw,ih)=>{
            if(!current()|| (typeof input.isFocused==='function'&&!input.isFocused()))return;
            const target=focusedFieldScrollTarget({inputY:iy,inputHeight:ih,viewportY:vy,viewportHeight:vh,scrollY:measuredScroll});
            if(target!==null)scroll.scrollTo({y:target,animated:false});
          });
        });
      });
    });
  },[enabled,invalidate,scrollRef]);
  const focus=useCallback(input=>{
    if(!enabled||!input)return;
    invalidate();
    const s=state.current;
    s.input=input;
    // Initial software-keyboard focus waits for its actual resized viewport.
    // Switching fields with a keyboard already open reveals the new field.
    if(s.keyboard||s.resized||Keyboard.isVisible?.())reveal();
  },[enabled,invalidate,reveal]);
  const blur=useCallback(input=>{
    if(state.current.input!==input)return;
    invalidate();
    state.current.input=null;
  },[invalidate]);
  const onLayout=useCallback(event=>{
    if(!enabled)return;
    const height=event.nativeEvent.layout.height,s=state.current,previous=s.height;
    s.height=height;
    if(previous>0&&height<previous-1){s.resized=true;reveal();}
    else if(previous>0&&height>previous+1){s.resized=false;}
  },[enabled,reveal]);
  useEffect(()=>{
    const s=state.current;
    invalidate();s.input=null;s.keyboard=false;s.resized=false;
    // The actual scroll offset is measured from the native content origin.
    if(!enabled)return;
    const show=Keyboard.addListener('keyboardDidShow',()=>{s.keyboard=true;reveal();});
    const hide=Keyboard.addListener('keyboardDidHide',()=>{s.keyboard=false;s.resized=false;invalidate();});
    return ()=>{invalidate();s.input=null;show.remove();hide.remove();};
  },[enabled,page,invalidate,reveal]);
  const context=useMemo(()=>enabled?{focus,blur}:null,[enabled,focus,blur]);
  return {context,onLayout,onScrollBeginDrag:invalidate};
}
