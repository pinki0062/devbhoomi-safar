import React, {createContext,forwardRef,useCallback,useContext,useEffect,useMemo,useRef,useState} from 'react';
import {Keyboard,StatusBar,Text,View,TextInput as NativeTextInput} from 'react-native';
import {FORM_HINT_COLOR} from './formGuidance.mjs';
import {createFocusedInputController} from './focusedInputController.mjs';

// A module-level wrapper maintains the same component identity across every
// keystroke in every role. Outside Android it retains native focus behavior.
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
    style={[{minWidth:0,maxWidth:'100%',flexShrink:1},props.style,props.multiline?{textAlignVertical:'top'}:null]}
    onFocus={controller ? event=>{controller.focus(inputRef.current);onFocus?.(event);} : onFocus}
    onBlur={controller ? event=>{controller.blur(inputRef.current);onBlur?.(event);} : onBlur}/>;
  return fieldTitle ? <View style={{marginBottom:8}}>
    <Text style={{fontSize:14,fontWeight:'bold',marginBottom:6,color:'#112C43'}}>{fieldTitle}</Text>
    {input}
  </View> : input;
});

// Historic export name is retained for existing imports; the controller now
// applies to every Android input, including custom registration and login.
export function useDriverFocusController(scrollRef,enabled,scope){
  const [keyboardOpen,setKeyboardOpen]=useState(false);
  const [keyboardOverlayInset,setKeyboardOverlayInset]=useState(0);
  const controller=useMemo(()=>createFocusedInputController({
    getScroll:()=>scrollRef.current,
    requestFrame:callback=>requestAnimationFrame(callback),
    cancelFrame:id=>cancelAnimationFrame(id),
    isKeyboardVisible:()=>Keyboard.isVisible?.()===true,
    onOverlayInset:setKeyboardOverlayInset,
  }),[scrollRef]);
  useEffect(()=>{
    controller.reset();
    setKeyboardOpen(enabled && Keyboard.isVisible?.()===true);
    if(!enabled)return undefined;
    const show=Keyboard.addListener('keyboardDidShow',event=>{
      controller.keyboardDidShow(event.endCoordinates?.height,event.endCoordinates?.screenY,StatusBar.currentHeight||0);
      setKeyboardOpen(true);
    });
    const hide=Keyboard.addListener('keyboardDidHide',()=>{
      controller.keyboardDidHide();
      setKeyboardOpen(false);
    });
    return ()=>{controller.reset();show.remove();hide.remove();};
  },[controller,enabled,scope]);
  const context=useMemo(()=>enabled?{focus:controller.focus,blur:controller.blur}:null,[enabled,controller]);
  const onLayout=useCallback(event=>controller.onLayout(event.nativeEvent.layout.height),[controller]);
  const onScroll=useCallback(event=>controller.onScroll(event.nativeEvent.contentOffset.y,event.nativeEvent.contentSize?.height),[controller]);
  const onContentSizeChange=useCallback((_width,height)=>controller.onContentSizeChange(height),[controller]);
  return {context,keyboardOpen,keyboardOverlayInset,onLayout,onScroll,onContentSizeChange,onScrollBeginDrag:controller.onScrollBeginDrag};
}
