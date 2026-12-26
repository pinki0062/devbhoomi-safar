// Build from the existing project's installed/locked Supabase JS SDK only.
// No hosting, credentials, external CDN or production target is configured here.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const target=path.join(root,'desktop-sos-dist');
const mode=process.argv.includes('--demo')?'demo':'staging';
if(fs.existsSync(target))throw Error('Refused to overwrite existing desktop-sos-dist. Remove it deliberately after review.');
const files=['index.html','style.css','app.mjs'];
const vendor=path.join(root,'node_modules/@supabase/supabase-js/dist/umd/supabase.js');
let config={};
if(mode==='staging'){
  const source=fs.readFileSync(path.join(root,'src/services/supabase.js'),'utf8');
  const url=source.match(/const SUPABASE_URL = '([^']+)'/)?.[1];
  const publishableKey=source.match(/const SUPABASE_PUBLISHABLE_KEY = '([^']+)'/)?.[1];
  if(url!=='https://skjrjqavyarvvqbuveyn.supabase.co'||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(publishableKey||''))throw Error('Refused non-staging or non-publishable configuration');
  if(!fs.existsSync(vendor))throw Error('Missing locked Supabase SDK. Run approved npm ci validation first.');
  config={url,publishableKey};
}
fs.mkdirSync(path.join(target,'vendor'),{recursive:true});
for(const f of files)fs.copyFileSync(path.join(root,'desktop-sos',f),path.join(target,f));
fs.copyFileSync(path.join(root,'src/services/sosAlarmCore.mjs'),path.join(target,'sosAlarmCore.mjs'));
fs.copyFileSync(path.join(root,'src/services/sirenRamp.mjs'),path.join(target,'sirenRamp.mjs'));
fs.copyFileSync(path.join(root,'assets/dsafar_siren_steady.wav'),path.join(target,'dsafar_siren_steady.wav'));
if(mode==='staging')fs.copyFileSync(vendor,path.join(target,'vendor/supabase.js'));
else fs.writeFileSync(path.join(target,'vendor/supabase.js'),'// Demo: no network SDK.\n');
fs.writeFileSync(path.join(target,'config.js'),'globalThis.DSAFAR_SOS_CONFIG='+JSON.stringify(config)+';\n');
console.log('Desktop SOS '+mode+' static bundle ready. No deployment performed.');
