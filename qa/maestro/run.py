#!/usr/bin/env python3
"""Devbhoomi Safar staging UI runner. No APK build, install, deploy, DB writes or paid services."""
import argparse, hashlib, json, os, pathlib, re, shutil, subprocess, sys, tempfile, zipfile
from collections import Counter
from datetime import datetime, timezone

ROOT = pathlib.Path(__file__).resolve().parent
PACKAGE = "com.devbhoomisafar.app"
STAGING = "skjrjqavyarvvqbuveyn"
LIVE = "azxlgjqxhncamdykdzjn"
COUNTS = {"LOGIN":10,"BOOK":20,"PARCEL":15,"DRIVER":20,"HOTEL":15,"PAY":20}
PROFILES = {"public","customer","driver","driver-new","driver-registration","driver-no-vehicle","hotel","hotel-new","hotel-registration","admin-owner"}
def fail(message):
    raise RuntimeError(message)
def digest(path):
    with open(path,"rb") as fh:
        return hashlib.file_digest(fh,"sha256").hexdigest()
def command(args, timeout=45, cwd=None):
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout, cwd=cwd, check=True)
def report_status(case, returncode):
    if not case["flow"]: return "BLOCKED_NO_SAFE_UI_FLOW"
    if returncode is None: return "NOT_RUN"
    if returncode == 0: return "UI_PASS_ONLY"
    return "UI_FAIL"

def check():
    if not __debug__: fail("Do not run Python with -O; validation assertions must be enabled")
    data = json.loads((ROOT/"case-map.json").read_text(encoding="utf-8"))
    assert data["staging_project_ref"] == STAGING
    cases = data["cases"]
    matrix = (ROOT/data["source_matrix"]).read_text(encoding="utf-8")
    ids = re.findall(r"^\|\s*((?:LOGIN|BOOK|PARCEL|DRIVER|HOTEL|PAY)-\d{2})\s*\|",matrix,re.M)
    expected = [f"{k}-{i:02d}" for k,n in COUNTS.items() for i in range(1,n+1)]
    assert ids == expected == [c["id"] for c in cases], "Acceptance matrix drift"
    assert len(ids) == len(set(ids)) == 100
    flow_names = {c["flow"] for c in cases if c["flow"]}
    assert len(flow_names) == sum(bool(c["flow"]) for c in cases)
    assert flow_names == {x.relative_to(ROOT).as_posix() for x in (ROOT/"flows").glob("*.yaml")}
    for c in cases:
        assert c["status"] == "NOT_RUN" and c["remaining_evidence"] and c["expected"]
        assert c["coverage"] == ("UI_PROBE_ONLY" if c["flow"] else "NO_SAFE_UI_FLOW_YET")
        if c["flow"]: assert c["profile"] in PROFILES and c["ui_assertion"]
        assert report_status(c,0) != "PASS"
    # Files intentionally use YAML document header + JSON command lines; validate all
    # JSON, Maestro command allowlist and recursive helper paths without dependencies.
    allowed = {"launchApp","tapOn","assertVisible","assertNotVisible","scrollUntilVisible",
               "extendedWaitUntil","inputText","hideKeyboard","pressKey","runFlow","stopApp"}
    def validate_command(cmd, path, stack):
        if isinstance(cmd,str):
            assert cmd == "hideKeyboard"; return
        assert isinstance(cmd,dict) and len(cmd)==1 and next(iter(cmd)) in allowed
        if "runFlow" in cmd:
            value=cmd["runFlow"]
            if "file" in value:
                target=(path.parent/value["file"]).resolve()
                assert target.parent == ROOT/"common" and target.is_file() and target not in stack
                validate_flow(target,stack|{target})
            else:
                assert "when" in value and value["commands"]
                for child in value["commands"]: validate_command(child,path,stack)
        if "launchApp" in cmd and cmd["launchApp"].get("clearState"):
            assert path.name == "public.yaml", "Only disposable public profile may wipe state"
        if "tapOn" in cmd:
            label=cmd["tapOn"].get("text","")
            assert label not in {"Demo","Turn Subscription Controls ON","Give missed call","AI कमांड चलाएँ"}
    def validate_flow(path,stack):
        lines=path.read_text(encoding="utf-8").splitlines()
        assert lines[:2]==[f"appId: {PACKAGE}","---"] and len(lines)>2
        for line in lines[2:]:
            assert line.startswith("- ")
            validate_command(json.loads(line[2:]),path,stack)
    all_flows=sorted(ROOT.rglob("*.yaml"))
    for path in all_flows: validate_flow(path,{path})
    assert report_status({"flow":"x"},0)=="UI_PASS_ONLY"
    assert report_status({"flow":"x"},1)=="UI_FAIL"
    assert report_status({"flow":"x"},None)=="NOT_RUN"
    assert report_status({"flow":None},0)=="BLOCKED_NO_SAFE_UI_FLOW"
    print(f"STATIC CHECK OK: {len(cases)} IDs, {len(flow_names)} case flows, {len(all_flows)-len(flow_names)} common flows; {100-len(flow_names)} cases blocked; zero acceptance PASS")
    return data

def verify_candidate(args, data):
    for exe in ("maestro","adb","aapt","apksigner","git"):
        if not shutil.which(exe): fail(f"Required executable unavailable: {exe}")
    apk=args.apk.resolve()
    receipt=json.loads(args.receipt.read_text(encoding="utf-8"))
    for key in ("sha256","source_commit","version_code","package","staging_project_ref"):
        if key not in receipt: fail(f"Missing build receipt field: {key}")
    if receipt["package"]!=PACKAGE or receipt["staging_project_ref"]!=STAGING:
        fail("Not the expected staging build")
    if digest(apk)!=receipt["sha256"].lower(): fail("APK SHA-256 mismatch")
    commit=receipt["source_commit"]
    if not re.fullmatch(r"[0-9a-f]{40}",commit): fail("Expected full Git commit SHA")
    source_root=ROOT.parent.parent
    # Require candidate source to include the approved Step 1 commit (ad fix was before it).
    command(["git","-C",str(source_root),"merge-base","--is-ancestor",
             "98885b62bd1d41a414a750a0ada628888458f7f3",commit])
    # Candidate must contain the exact source blob reviewed by these selectors;
    # a changed App.js needs a new reviewed mapping before executing.
    actual_blob=command(["git","-C",str(source_root),"rev-parse",commit+":App.js"]).stdout.strip()
    if actual_blob!=data["reviewed_app_source_blob"]: fail("App.js changed; review selectors and update candidate mapping first")
    command(["apksigner","verify",str(apk)])
    badging=command(["aapt","dump","badging",str(apk)]).stdout
    if not re.search(r"package: name='"+re.escape(PACKAGE)+r"' versionCode='"+str(int(receipt["version_code"]))+r"'",badging):
        fail("APK package/versionCode mismatch")
    with zipfile.ZipFile(apk) as z:
        candidates=[n for n in z.namelist() if n.endswith(".bundle") or n.endswith(".hbc")]
        if not candidates: fail("No JS/Hermes bundle found in APK")
        payload=b"".join(z.read(n) for n in candidates)
        def contains(ref):
            return ref.encode() in payload or ref.encode("utf-16le") in payload
        if not contains(STAGING) or contains(LIVE): fail("Cannot prove staging-only backend from bundle")
    adb=["adb","-s",args.device]
    if command(adb+["get-state"]).stdout.strip()!="device": fail("Selected Android device not ready")
    path=command(adb+["shell","pm","path",PACKAGE]).stdout.strip().splitlines()
    if len(path)!=1 or not path[0].startswith("package:"): fail("Install the exact single APK on the disposable device first")
    with tempfile.TemporaryDirectory(prefix="dsafar-identity-") as tmp:
        installed=pathlib.Path(tmp)/"installed.apk"
        command(adb+["pull",path[0][8:],str(installed)],timeout=120)
        if digest(installed)!=receipt["sha256"].lower(): fail("Installed APK differs from selected APK")
    receipt={k:receipt[k] for k in ('sha256','source_commit','version_code','package','staging_project_ref')}
    return receipt, {
        "model":command(adb+["shell","getprop","ro.product.model"]).stdout.strip(),
        "android":command(adb+["shell","getprop","ro.build.version.release"]).stdout.strip()
    }

def main():
    parser=argparse.ArgumentParser()
    action=parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--check",action="store_true")
    action.add_argument("--run",action="store_true")
    parser.add_argument("--apk",type=pathlib.Path)
    parser.add_argument("--receipt",type=pathlib.Path)
    parser.add_argument("--device")
    parser.add_argument("--profile",choices=sorted(PROFILES))
    parser.add_argument("--case",action="append",help="Optional subset of case IDs for this profile")
    parser.add_argument("--confirm-disposable-staging",action="store_true")
    parser.add_argument("--report",type=pathlib.Path)
    args=parser.parse_args()
    data=check()
    if args.check:return 0
    if not (args.apk and args.receipt and args.device and args.profile and args.report and args.confirm_disposable_staging):
        fail("Run requires exact APK, trusted build receipt, device, profile, report and explicit disposable Staging confirmation")
    if args.report.exists(): fail("Report already exists; choose a new filename")
    selected=[c for c in data["cases"] if c["flow"] and c["profile"]==args.profile and (not args.case or c["id"] in args.case)]
    if not selected or (args.case and set(args.case)!={c["id"] for c in selected}): fail("No matching cases or wrong profile for requested IDs")
    receipt,device=verify_candidate(args,data)
    report={"started_utc":datetime.now(timezone.utc).isoformat(),"candidate":receipt,
            "device":device,"profile":args.profile,"acceptance":"NOT_CERTIFIED","cases":[]}
    chosen={c["id"] for c in selected}
    for c in data["cases"]:
        report["cases"].append({"id":c["id"],"status":"BLOCKED_NO_SAFE_UI_FLOW" if not c["flow"] else "NOT_RUN",
            "acceptance_status":"NOT_RUN","remaining_evidence":c["remaining_evidence"]})
    entries={c["id"]:c for c in report["cases"]}
    args.report.parent.mkdir(parents=True,exist_ok=True)
    def save():
        report["counts"]=dict(Counter(c["status"] for c in report["cases"]))
        report["acceptance"]="NOT_CERTIFIED"
        tmp=args.report.with_name(args.report.name+".tmp")
        tmp.write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
        os.chmod(tmp,0o600); tmp.replace(args.report)
    save()
    for c in sorted(selected,key=lambda c:(c.get("run_last",False),c["id"])):
        row=entries[c["id"]]
        missing=[key for key in c["requires"] if not os.environ.get(key)]
        flags=[key for key in c["requires"] if key in {"MAESTRO_QA_ALLOW_LOGOUT","MAESTRO_QA_PICKER_FIXTURES"} and os.environ.get(key)!="1"]
        if missing or flags:
            row["status"]="BLOCKED_PREREQUISITES"; row["missing"]=sorted(set(missing+flags)); save(); continue
        print("RUN",c["id"],flush=True)
        # Never collect/log credentials, OTP, screenshots or raw terminal output in report.
        # Maestro has its own diagnostic artifacts; put them in temporary private folders.
        try:
            with tempfile.TemporaryDirectory(prefix="dsafar-maestro-") as work:
                proc=subprocess.run(["maestro","--device",args.device,"test",str(ROOT/c["flow"])],
                    cwd=work,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=600)
                row["status"]=report_status(c,proc.returncode)
                row["maestro_exit_code"]=proc.returncode
        except (subprocess.TimeoutExpired,OSError):
            row["status"]="UI_EXECUTION_ERROR"
        if row["status"]=="UI_FAIL": row["acceptance_status"]="FAIL_PENDING_TRIAGE"
        print(c["id"],row["status"],flush=True); save()
    report["finished_utc"]=datetime.now(timezone.utc).isoformat(); save()
    return 0 if all(entries[k]["status"]=="UI_PASS_ONLY" for k in chosen) else 2

if __name__=="__main__":
    try: sys.exit(main())
    except (RuntimeError,AssertionError,ValueError,KeyError,OSError,subprocess.SubprocessError) as exc:
        # No raw subprocess logs or secrets in the console.
        print("STOP:",str(exc) if isinstance(exc,(RuntimeError,AssertionError)) else type(exc).__name__,file=sys.stderr)
        sys.exit(2)
