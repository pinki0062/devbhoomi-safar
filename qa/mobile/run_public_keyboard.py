#!/usr/bin/env python3
"""Same-candidate, draft-only public keyboard and responsive emulator probes."""
import argparse,importlib.util,json,os,pathlib,re,subprocess,tempfile,time
from datetime import datetime,timezone
root=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--apk',type=pathlib.Path,required=True);p.add_argument('--receipt',type=pathlib.Path,required=True);p.add_argument('--device',required=True);p.add_argument('--report',type=pathlib.Path,required=True);p.add_argument('--confirm-disposable-staging',action='store_true');p.add_argument('--targeted',action='store_true');a=p.parse_args()
assert a.confirm_disposable_staging and not a.report.exists()
spec=importlib.util.spec_from_file_location('maestro_runner',root/'qa/maestro/run.py');r=importlib.util.module_from_spec(spec);spec.loader.exec_module(r)
receipt,device=r.verify_candidate(a,r.check())
assert receipt['version_code']==384
adb=['adb','-s',a.device]
def call(*args,check=True,timeout=40):
 return subprocess.run(adb+list(args),capture_output=True,text=True,check=check,timeout=timeout)
report={'candidate':receipt,'device':device,'acceptance':'NOT_CERTIFIED','scope':'targeted-two' if a.targeted else 'all-eight','cases':[],'safe_area':[],'external_blocked':['Local Taxi OFF','authenticated Driver/Hotel/Admin/OTP and Hotel booking fixture','physical Hindi IME and hardware siren/ads','gesture/three-button actual-device acceptance']}
def save():
 a.report.parent.mkdir(parents=True,exist_ok=True);a.report.write_text(json.dumps(report,indent=2)+'\n');os.chmod(a.report,0o600)
def probe_safe_area(variant):
 # UI probe is a local test-only instrumentation from the same run. Only
 # resource IDs and geometry are emitted, not arbitrary labels or user content.
 result=call('shell','am','instrument','-w','com.dsafar.qa.windowprobe/.WindowProbe',check=False).stdout
 m=re.search(r'^INSTRUMENTATION_RESULT: dsafar_window_probe=(\{.*\})\s*$',result,re.M)
 row={'variant':variant,'status':'NOT_OBSERVED'}
 if m:
  data=json.loads(m.group(1))
  if data.get('safe_area_overlap') is True:
   row={'variant':variant,'status':'OVERLAP','bounds':data.get('safe_bounds',{})}
  elif data.get('safe_area_observed') is True:
   row={'variant':variant,'status':'BOUNDS_PASS','bounds':data.get('safe_bounds',{})}
 report['safe_area'].append(row);save()
 return row['status']!='OVERLAP'
def run(variant,names):
 ok=True
 for name in names:
  flow=root/'qa/mobile/keyboard'/('parcel-small.yaml' if variant=='small-large-font' and name=='parcel' else f'{name}.yaml')
  env=dict(os.environ,DSAFAR_DIAG_VARIANT=('targeted-'+variant if a.targeted else variant))
  try:
   with tempfile.TemporaryDirectory(prefix='dsafar-keyboard-') as tmp:
    result=subprocess.run(['maestro','--device',a.device,'test',str(flow)],cwd=tmp,env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=600)
   status='UI_PASS_ONLY' if result.returncode==0 else 'UI_FAIL'
  except (OSError,subprocess.TimeoutExpired):status='UI_EXECUTION_ERROR'
  report['cases'].append({'variant':variant,'id':name,'status':status});save()
  print('MOBILE',variant,name,status,flush=True)
  ok=ok and status=='UI_PASS_ONLY'
  if name=='public-login' and status=='UI_PASS_ONLY':ok=probe_safe_area(variant) and ok
 return ok
font=call('shell','settings','get','system','font_scale').stdout.strip()
nav_options=['com.android.internal.systemui.navbar.gestural','com.android.internal.systemui.navbar.threebutton']
def nav_current():
 lines=call('shell','cmd','overlay','list','--user','0',check=False).stdout.splitlines()
 return next((v for v in nav_options if any(line.strip()=='[x] '+v for line in lines)),None)
original_nav=nav_current();report['navigation']={'default':original_nav or 'NOT_OBSERVED','alternate':'NOT_RUN'}
ok=True
try:
 ok=run('default',['public-login'] if a.targeted else ['public-login','personal-stops','sharing-search','parcel','hotel-search','admin-login'])
 # Stop the app and IME before a resolution/overlay change, avoiding stale surfaces.
 call('shell','am','force-stop','com.devbhoomisafar.app')
 time.sleep(1)
 # Smaller physical resolution at same emulator density, increased system font.
 call('shell','wm','size','720x1280')
 call('shell','settings','put','system','font_scale','1.3')
 if original_nav:
  alternate=next(v for v in nav_options if v!=original_nav)
  changed=call('shell','cmd','overlay','enable-exclusive','--category','--user','0',alternate,check=False)
  time.sleep(1)
  report['navigation']['alternate']=alternate if changed.returncode==0 and nav_current()==alternate else 'BLOCKED_OR_UNVERIFIED'
 else:report['navigation']['alternate']='BLOCKED_OR_UNVERIFIED'
 time.sleep(4)
 ok=run('small-large-font',['parcel'] if a.targeted else ['public-login','parcel']) and ok
finally:
 if original_nav and nav_current()!=original_nav:call('shell','cmd','overlay','enable-exclusive','--category','--user','0',original_nav,check=False)
 call('shell','wm','size','reset',check=False)
 if font=='null' or not font:call('shell','settings','delete','system','font_scale',check=False)
 else:call('shell','settings','put','system','font_scale',font,check=False)
 # Read only boolean crash/ANR markers from current run; never save raw logcat.
 logs=call('logcat','-d','-b','all','-v','threadtime',check=False)
 report['logcat_complete']=logs.returncode==0
 report['app_anr']=bool(re.search(r'ANR in com\.devbhoomisafar\.app',logs.stdout))
 report['app_androidruntime_process_record']=bool(re.search(r'Process: com\.devbhoomisafar\.app[^\n]*PID:',logs.stdout))
 report['finished_utc']=datetime.now(timezone.utc).isoformat();save()
assert ok and report['logcat_complete'] and not report['app_anr'] and not report['app_androidruntime_process_record'], 'Public keyboard or responsive UI assertion failed; inspect status-only evidence'
