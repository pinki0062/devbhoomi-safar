import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {mkdtempSync,writeFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const run=(file,required)=>spawnSync(process.execPath,['-e',"console.log(require('./app.config.js').expo.android.googleServicesFile || 'not-configured')"],{cwd:new URL('..',import.meta.url),env:{...process.env,DSAFAR_GOOGLE_SERVICES_FILE:file,DSAFAR_REQUIRE_ANDROID_PUSH:required},encoding:'utf8'});
test('final push build fails closed without a matching Firebase config',()=>{
 assert.notEqual(run('','1').status,0);
 assert.equal(run('','0').status,0);
 const dir=mkdtempSync(join(tmpdir(),'dsafar-fcm-'));
 try{
  const file=join(dir,'config.json');
  const data={project_info:{project_id:'fixture',project_number:'123'},client:[{client_info:{android_client_info:{package_name:'wrong.package'},mobilesdk_app_id:'fixture'}}]};
  writeFileSync(file,JSON.stringify(data));
  assert.notEqual(run(file,'1').status,0);
  data.client[0].client_info.android_client_info.package_name='com.devbhoomisafar.app';
  writeFileSync(file,JSON.stringify(data));
  const result=run(file,'1');assert.equal(result.status,0);assert.equal(result.stdout.trim(),file);
 }finally{rmSync(dir,{recursive:true,force:true});}
});
