import test from 'node:test';
import assert from 'node:assert/strict';
import {createFocusedInputController} from '../src/services/focusedInputController.mjs';

function harness({height=700,offset=0,content=1600}={}) {
 let next=0,queue=new Map(),calls=[],delayed=[],delay=false,visible=false;
 const frame=fn=>{queue.set(++next,fn);return next;};
 const measured=fn=>delay?delayed.push(fn):fn();
 const flush=()=>{const items=[...queue.values()];queue.clear();items.forEach(fn=>fn());};
 const flushMeasurements=()=>{while(delayed.length)delayed.shift()();};
 const scroll={
  getNativeScrollRef:()=>({measureInWindow:cb=>measured(()=>cb(0,80,400,height))}),
  scrollTo:({y,animated})=>{calls.push({y,animated});offset=y;c.onScroll(offset,content);},
 };
 const c=createFocusedInputController({getScroll:()=>scroll,requestFrame:frame,cancelFrame:id=>queue.delete(id),isKeyboardVisible:()=>visible});
 c.onLayout(height);c.onScroll(offset,content);
 const input=(contentY,h=48)=>({isFocused:()=>true,measureInWindow:cb=>measured(()=>cb(0,80+contentY-offset,300,h))});
 return {c,input,flush,flushMeasurements,calls,setDelay:v=>delay=v,
  resize:v=>{height=v;c.onLayout(v);},show:(h=300)=>{visible=true;c.keyboardDidShow(h);},
  hide:()=>{visible=false;c.keyboardDidHide();},setOffset:v=>{offset=v;c.onScroll(v,content);}};
}
test('soft keyboard resize reveals only the hidden part for every input, never scrolls a visible field',()=>{
 const h=harness();h.c.focus(h.input(570));h.flush();assert.deepEqual(h.calls,[]);
 h.resize(400);h.show();h.flush();
 assert.deepEqual(h.calls,[{y:230,animated:false}]);
 h.c.onContentSizeChange(1700);h.flush();assert.equal(h.calls.length,1);
});
test('switch focus while keyboard open, cancel stale measurement and reveal newest field only',()=>{
 const h=harness();h.resize(400);h.show();
 const old=h.input(800),next=h.input(160);
 h.setDelay(true);h.c.focus(old);h.flush();h.c.blur(old);h.c.focus(next);h.flush();h.flushMeasurements();
 assert.deepEqual(h.calls,[]);
});
test('switch to different lower field uses measured current offset, not an initial or guessed origin',()=>{
 const h=harness({offset:300});h.resize(400);h.show();h.c.focus(h.input(660));h.flush();
 assert.deepEqual(h.calls,[{y:320,animated:false}]);
 h.c.focus(h.input(820));h.flush();assert.deepEqual(h.calls,[{y:320,animated:false},{y:480,animated:false}]);
});
test('keyboard hide cancels queued work and preserves existing scroll, even when layout grows first',()=>{
 const h=harness({offset:220});h.resize(400);h.show();h.c.focus(h.input(900));
 h.resize(700);h.c.onContentSizeChange(1800);h.hide();h.flush();assert.deepEqual(h.calls,[]);
});
test('manual scrolling overrides pending reveal until the user selects the next field',()=>{
 const h=harness();h.resize(400);h.show();h.c.focus(h.input(800));h.c.onScrollBeginDrag();
 h.setOffset(100);h.c.onContentSizeChange(1700);h.flush();assert.deepEqual(h.calls,[]);
 h.c.focus(h.input(700));h.flush();assert.deepEqual(h.calls,[{y:360,animated:false}]);
});
test('page or role reset invalidates stale frame and async geometry callbacks',()=>{
 const h=harness();h.resize(400);h.show();h.setDelay(true);h.c.focus(h.input(900));h.flush();h.c.reset();h.flushMeasurements();
 assert.deepEqual(h.calls,[]);
});
test('overlay fallback reduces visible height once when adjustResize did not resize',()=>{
 const h=harness();h.c.focus(h.input(570));h.flush();h.show(300);h.flush();
 assert.deepEqual(h.calls,[{y:230,animated:false}]);
});
test('Android IME without keyboard event is handled by actual viewport shrink',()=>{
 const h=harness();h.c.focus(h.input(570));h.flush();h.resize(400);h.flush();
 assert.deepEqual(h.calls,[{y:230,animated:false}]);
});
test('keyboard-open chrome removal remeasures the new visible viewport, not an IME close',()=>{
 const h=harness();h.c.focus(h.input(560));h.flush();
 h.resize(250);h.show(300);h.resize(360);h.flush();
 assert.deepEqual(h.calls,[{y:260,animated:false}]);
 h.resize(700);h.hide();h.flush();assert.equal(h.calls.length,1);
});
