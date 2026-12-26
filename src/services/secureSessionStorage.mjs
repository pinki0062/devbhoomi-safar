// Supabase sessions can exceed a single Keychain/Keystore value. Preserve
// existing sessions while migrating plaintext legacy AsyncStorage once.
const VERSION=1,MAX_PARTS=80,CHUNK_CHARS=450;
const manifestKey=key=>key+'.secure.manifest';
const partKey=(key,generation,index)=>key+'.secure.'+generation+'.'+index;
const validManifest=m=>m&&m.v===VERSION&&(/^([a-f0-9]{32})$/.test(m.g)||m.g==='deleted')&&Number.isInteger(m.n)&&m.n>=0&&m.n<=MAX_PARTS&&(m.g==='deleted'?m.n===0:m.n>0);
const split=value=>{const chars=Array.from(value),out=[];for(let i=0;i<chars.length;i+=CHUNK_CHARS)out.push(chars.slice(i,i+CHUNK_CHARS).join(''));return out;};
export function createSecureSessionStorage({secure,legacy,randomGeneration,options={}}){
 const locks=new Map();
 const serialize=(key,fn)=>{
   if(!/^[a-zA-Z0-9._-]+$/.test(key))return Promise.reject(new Error('Invalid secure session storage key'));
   const run=(locks.get(key)||Promise.resolve()).catch(()=>{}).then(fn);
   locks.set(key,run);
   return run.finally(()=>{if(locks.get(key)===run)locks.delete(key)});
 };
 const readManifest=async(key)=>{
   const raw=await secure.getItemAsync(manifestKey(key),options);
   if(raw===null)return null;
   let m;try{m=JSON.parse(raw)}catch{throw new Error('Secure session index invalid')};
   if(!validManifest(m))throw new Error('Secure session index invalid');
   return m;
 };
 const clean=async(key,m)=>{if(m&&m.n>0)await Promise.allSettled(Array.from({length:m.n},(_,i)=>secure.deleteItemAsync(partKey(key,m.g,i),options)));};
 const write=async(key,value,previous)=>{
   if(typeof value!=='string')throw new Error('Invalid session data');
   const parts=split(value),g=randomGeneration();
   if(parts.length<1||parts.length>MAX_PARTS||!/^[a-f0-9]{32}$/.test(g))throw new Error('Secure session too large');
   const next={v:VERSION,g,n:parts.length};
   try{
     // Commit metadata last; a failed refresh must never invalidate the prior session.
     for(let i=0;i<parts.length;i++)await secure.setItemAsync(partKey(key,g,i),parts[i],options);
     await secure.setItemAsync(manifestKey(key),JSON.stringify(next),options);
   }catch(e){await clean(key,next);throw e}
   await clean(key,previous);
   // The secure index is authoritative, so even if migration cleanup fails,
   // the old plaintext token cannot be restored by this adapter.
   await legacy.removeItem(key);
 };
 return {
   getItem:key=>serialize(key,async()=>{
     const m=await readManifest(key);
     if(m?.g==='deleted')return null;
     if(m){
       const values=await Promise.all(Array.from({length:m.n},(_,i)=>secure.getItemAsync(partKey(key,m.g,i),options)));
       if(values.some(v=>typeof v!=='string'))throw new Error('Secure session incomplete');
       return values.join('');
     }
     const previous=await legacy.getItem(key);
     if(previous===null)return null;
     await write(key,previous,null);return previous;
   }),
   setItem:(key,value)=>serialize(key,async()=>write(key,value,await readManifest(key))),
   removeItem:key=>serialize(key,async()=>{
     const m=await readManifest(key);
     // Commit a tombstone before removal so an interrupted logout cannot
     // accidentally re-import an old plaintext refresh token.
     await secure.setItemAsync(manifestKey(key),JSON.stringify({v:VERSION,g:'deleted',n:0}),options);
     await clean(key,m);await legacy.removeItem(key);
   })
 };
}
