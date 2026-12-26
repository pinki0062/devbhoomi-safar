import React,{forwardRef,useState} from 'react';
import {View,Text as NativeText,StyleSheet,useWindowDimensions} from 'react-native';
import {shouldStackRow} from './responsiveGeometry.mjs';

// Native text keeps the full system font scale; no ellipsis or forced single line.
export const ResponsiveText=forwardRef(function ResponsiveText({style,...props},ref){
 return <NativeText {...props} ref={ref} style={[s.text,style]}/>;
});
// Stable component and child wrappers keep focused TextInputs mounted while the
// row rearranges; narrow or high font-scale layouts stack rather than overflow.
export function ResponsiveRow({style,children,mode='auto',minCellWidth=132,onLayout,...props}){
 const {width:windowWidth,fontScale}=useWindowDimensions();
 const [width,setWidth]=useState(0);
 const items=React.Children.toArray(children);
 const gap=8, stacked=mode==='auto'&&shouldStackRow(width||Math.min(windowWidth,980)-32,fontScale,items.length,minCellWidth,gap);
 const handleLayout=event=>{
  const measured=event.nativeEvent.layout.width;
  if(measured>0)setWidth(old=>Math.abs(old-measured)>1?measured:old);
  onLayout?.(event);
 };
 if(mode==='wrap')return <View {...props} onLayout={handleLayout} style={[style,s.wrap]}>
  {items.map((child,i)=>React.isValidElement(child)&&child.type===ResponsiveText
   ?React.cloneElement(child,{key:child.key||i,style:[child.props.style,s.shrink]}):child)}
 </View>;
 return <View {...props} onLayout={handleLayout} style={[style,s.auto,stacked?s.stack:s.row]}>
  {items.map((child,i)=>{
   const weight=React.isValidElement(child)?Math.max(1,Number(StyleSheet.flatten(child.props.style)?.flex)||1):1;
   const inner=React.isValidElement(child)&&[View,NativeText,ResponsiveText].includes(child.type)
    ?React.cloneElement(child,{style:[child.props.style,s.cellContent]}):child;
   return <View key={React.isValidElement(child)?child.key||i:i} style={stacked?s.stackCell:[s.rowCell,{flexGrow:weight}]}>{inner}</View>;
  })}
 </View>;
}
const s=StyleSheet.create({
 text:{flexShrink:1,minWidth:0,maxWidth:'100%'},
 shrink:{flexShrink:1,minWidth:0,maxWidth:'100%'},
 wrap:{flexDirection:'row',flexWrap:'wrap',minWidth:0,maxWidth:'100%'},
 auto:{gap:8,minWidth:0,maxWidth:'100%',alignItems:'stretch'},
 stack:{flexDirection:'column'},row:{flexDirection:'row',flexWrap:'nowrap'},
 stackCell:{width:'100%',minWidth:0},rowCell:{flexBasis:0,flexShrink:1,minWidth:0,maxWidth:'100%'},
 cellContent:{flex:0,flexGrow:0,flexShrink:1,minWidth:0,maxWidth:'100%',width:'100%'},
});
