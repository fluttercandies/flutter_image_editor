#!/usr/bin/env python3
"""Run the actual native iOS editor and merger JPEG regression on a simulator."""
# SPDX-License-Identifier: Apache-2.0
import hashlib
import json
import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import tempfile
import zipfile

repo = pathlib.Path(__file__).resolve().parents[2]
receipt = pathlib.Path(os.environ.get("RUNNER_TEMP", tempfile.gettempdir())) / "image-editor-jpeg-color-regression"
receipt.mkdir(parents=True, exist_ok=True)
temp = pathlib.Path(tempfile.mkdtemp(prefix="image-editor-color-"))
source = repo / "image_editor_common/ios/image_editor_common/Sources/image_editor_common"
header = source / "include/image_editor_common"

def run(argv, timeout=180, log=None, check=True):
    print("command:", " ".join(map(str, argv)), flush=True)
    try:
        p = subprocess.run(list(map(str, argv)), stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, text=True,
                           timeout=timeout, check=False)
    except subprocess.TimeoutExpired as exc:
        if log:
            partial = exc.stdout or b""
            if isinstance(partial, bytes):
                partial = partial.decode(errors="replace")
            (receipt / log).write_text(partial+f"\nTIMEOUT {timeout}s\n")
        raise
    if log:
        (receipt / log).write_text(p.stdout)
    if p.returncode and check:
        raise RuntimeError(f"{argv[0]} exit {p.returncode}\n{p.stdout[-4000:]}")
    return p.stdout

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

# The normal Test iOS build job already installs Flutter and its iOS engine.
# Use that toolchain's simulator headers, no additional remote code/download.
flutter = shutil.which("flutter")
assert flutter, "Flutter must already be installed by the workflow"
engine_dir=pathlib.Path(flutter).resolve().parents[1]/"bin/cache/artifacts/engine"
header_candidates=sorted(engine_dir.glob("ios*/Flutter.xcframework/*/Flutter.framework/Headers/Flutter.h"))
headers=next((p for p in header_candidates if "simulator" in p.parents[2].name),None)
assert headers, "Flutter iOS simulator headers not found; run flutter precache --ios first"
framework_root=headers.parents[2]
arch = run(["uname", "-m"]).strip()
assert arch in ("arm64", "x86_64")
sdk = run(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"]).strip()
xcode = run(["xcodebuild", "-version"])
devices_json = run(["xcrun", "simctl", "list", "devices", "available", "-j"])
(receipt / "devices.json").write_text(devices_json)
devices = json.loads(devices_json)["devices"]
runtime_names = sorted(
    (k for k in devices if re.search(r"\.iOS-\d", k)),
    key=lambda k: tuple(map(int, re.findall(r"\d+", k.split(".iOS-")[1]))),
    reverse=True)
selected = next(
    ((runtime, device) for runtime in runtime_names for device in devices[runtime]
      if device.get("isAvailable", True) and device["name"].startswith("iPhone")),
    None)
assert selected, "No available iPhone simulator"
runtime, device = selected
udid = device["udid"]
run(["xcrun", "simctl", "bootstatus", udid, "-b"], timeout=300,
    log="boot.log")
bundle_id="org.fluttercandies.imageeditor.jpegregression"
app=temp/"Probe.app";app.mkdir()
with (app/"Info.plist").open("wb") as f:
    plistlib.dump({"CFBundleIdentifier":bundle_id,"CFBundleExecutable":"Probe","CFBundlePackageType":"APPL",
        "CFBundleName":"Image Editor JPEG Color Regression","CFBundleVersion":"1","CFBundleShortVersionString":"1.0",
        "MinimumOSVersion":"15.0","CFBundleSupportedPlatforms":["iPhoneSimulator"],"LSRequiresIPhoneOS":True,
        "UIDeviceFamily":[1,2],"UILaunchScreen":{},"UIApplicationSceneManifest":{
            "UIApplicationSupportsMultipleScenes":False,"UISceneConfigurations":{"UIWindowSceneSessionRoleApplication":[
            {"UISceneConfigurationName":"Probe Configuration","UISceneClassName":"UIWindowScene",
            "UISceneDelegateClassName":"ProbeSceneDelegate"}]}}},f)

# CoreGraphics color-space name API is iOS 10+, ImageIO sharing key is iOS
# 9.3+: production helper has availability guards. Current Xcode runners
# validate modern iOS; we do not imply iOS 9 device runtime coverage.
run(["xcrun","--sdk","iphonesimulator","clang","-fobjc-arc","-arch",arch,
    "-mios-simulator-version-min=15.0","-isysroot",sdk,"-I",header,"-I",source,"-F",framework_root,
    pathlib.Path(__file__).with_name("Probe.m"),source/"EditorUIImageHandler.m",source/"FIMerger.m",source/"FIConvertUtils.m",
    "-framework","UIKit","-framework","Foundation","-framework","CoreGraphics","-framework","CoreImage",
    "-framework","ImageIO","-framework","MobileCoreServices","-o",app/"Probe"],timeout=180,log="compile.log")
run(["codesign","--force","--sign","-",app],timeout=30)
run(["xcrun","simctl","install",udid,app],timeout=60)
data=pathlib.Path(run(["xcrun","simctl","get_app_container",udid,bundle_id,"data"]).strip())/"Documents"
log=run(["xcrun","simctl","launch","--terminate-running-process","--console",udid,bundle_id],timeout=240,log="run.log")
assert "JPEG_COLOR_PROBE_OK" in log,log[-500:]
report=json.loads((data/"report.json").read_text())
assert len(report["rows"]) == 288, "Expected 18 test cases with PNG and 15 JPEG output controls each"
for row in report["rows"]:
    name=row["file"]
    assert re.fullmatch(r"[a-z0-9-]+\.(png|jpg)",name),name
    path=data/name
    assert path.stat().st_size==row["bytes"]
    row["sha256"]=digest(path)
report["runtime"]=runtime;report["xcode"]=xcode;report["device_name"]=device["name"]
(receipt/"summary.json").write_text(json.dumps(report,indent=2)+"\n")
v={(x["case"],x["encoder"],x["quality"]):x for x in report["rows"]}
def icc_profile(data_bytes):
    # JPEG APP2 ICC_PROFILE segments are before scan data. Read marker
    # lengths rather than searching compressed data for profile text.
    assert data_bytes[:2]==b"\xff\xd8"
    pos=2; chunks={}; expected=None
    while pos<len(data_bytes):
        assert data_bytes[pos]==255
        while pos<len(data_bytes) and data_bytes[pos]==255:pos+=1
        marker=data_bytes[pos];pos+=1
        if marker in (0xda,0xd9):break
        if marker in range(0xd0,0xd8) or marker==1:continue
        size=int.from_bytes(data_bytes[pos:pos+2],"big")
        assert size>=2 and pos+size<=len(data_bytes)
        payload=data_bytes[pos+2:pos+size]
        if marker==0xe2 and payload.startswith(b"ICC_PROFILE\x00"):
            assert len(payload)>=14
            seq,total=payload[12],payload[13]
            assert expected is None or expected==total
            expected=total;assert seq not in chunks;chunks[seq]=payload[14:]
        pos+=size
    if not chunks:return None
    assert set(chunks)==set(range(1,expected+1))
    return b"".join(chunks[i] for i in range(1,expected+1))
def icc_description(profile):
    # ICC v2 'desc' or v4 'mluc'; allow a legitimate embedded sRGB
    # profile on SDKs that retain it, reject Generic/Wide Sharing.
    for i in range(int.from_bytes(profile[128:132],"big")):
        tag=profile[132+12*i:144+12*i]
        if tag[:4]!=b"desc":continue
        offset=int.from_bytes(tag[4:8],"big");size=int.from_bytes(tag[8:12],"big")
        chunk=profile[offset:offset+size]
        if chunk[:4]==b"desc":
            length=int.from_bytes(chunk[8:12],"big")
            return chunk[12:12+length].decode("ascii",errors="ignore").rstrip("\x00")
        if chunk[:4]==b"mluc":
            length=int.from_bytes(chunk[20:24],"big");off=int.from_bytes(chunk[24:28],"big")
            return chunk[off:off+length].decode("utf-16-be",errors="ignore")
    return ""
count=0
for row in report["rows"]:
    if row["encoder"]!="plugin":continue
    case,quality=row["case"],row["quality"]
    control=v[(case,"candidate",quality)]
    assert row["sha256"]==control["sha256"], (case,quality,"production helper mismatch")
    ref=v[(case,"png",100)]["srgb_samples"]
    found=row["srgb_samples"]
    assert found["white_tl"][:3]==[255]*3 and found["white_br"][:3]==[255]*3,(case,quality,found)
    opaque=[k for k in ref if len(ref[k])==4 and ref[k][3]==255]
    error=max(abs(a-b) for k in opaque for a,b in zip(found[k][:3],ref[k][:3]))
    assert error<=2,(case,quality,error)
    if row["input_space"] in ("kCGColorSpaceDeviceRGB","kCGColorSpaceGenericRGB"):
        profile=icc_profile((data/row["file"]).read_bytes())
        if profile:
            desc=icc_description(profile)
            assert "srgb" in desc.lower() and "generic" not in desc.lower() and "wide" not in desc.lower(),(case,quality,desc)
        legacy=v[(case,"legacy-uikit",quality)]["srgb_samples"]
        if "alpha" in case:
            alpha_error=max(abs(a-b) for k in ("alpha_clear","alpha_half") for a,b in zip(found[k][:3],legacy[k][:3]))
            assert alpha_error<=3,(case,quality,alpha_error)
    else:
        old=v[(case,"imageio-on",quality)]
        assert row["sha256"]==old["sha256"],(case,quality,"sRGB/P3 original behavior changed")
    print("PASS",case,quality,row["input_space"],"white",found["white_tl"],"opaque max error",error)
    count+=1
assert count==54
run(["xcrun","simctl","uninstall",udid,bundle_id],timeout=30,check=False)
shutil.rmtree(temp)
print(f"PASS {count} real native JPEG regressions; 18 PNG controls, quality 80/95/100")
