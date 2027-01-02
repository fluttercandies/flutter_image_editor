#!/usr/bin/env python3
"""Run a bounded, direct UIKit A/B on an ordinary GitHub iOS simulator."""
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

repo = pathlib.Path(__file__).resolve().parents[3]
receipt = repo / "lab-output" / "ios-mix-memory"
receipt.mkdir(parents=True, exist_ok=True)
temp = pathlib.Path(tempfile.mkdtemp(prefix="image-editor-mix-memory-"))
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

# The harness calls the native object with locally manufactured synthetic
# options. Flutter's open source public headers are solely compile-time
# declarations; no Flutter engine or Apple SDK is distributed.
engine = "95122026668d749d712dbdb069255e7385e5029f"
archive = temp / "flutter-ios-release.zip"
run(["curl", "-fLsS", "--retry", "2", "--max-time", "180",
     f"https://storage.googleapis.com/flutter_infra_release/flutter/{engine}/ios-release/artifacts.zip",
     "-o", archive], timeout=240)
expected_archive = "5abf16a0a11c722414637b7e0bf448c4bb81cbe648f041786b99a4eec9ce1bed"
assert digest(archive) == expected_archive, "Pinned Flutter header archive digest"
prefix = "Flutter.xcframework/ios-arm64_x86_64-simulator/Flutter.framework/Headers/"
framework_root = temp / "include"
header_dir = framework_root / "Flutter.framework/Headers"
header_dir.mkdir(parents=True)
header_hashes = {}
with zipfile.ZipFile(archive) as z:
    for name in z.namelist():
        if not name.startswith(prefix) or name.endswith("/"):
            continue
        leaf = name[len(prefix):]
        assert "/" not in leaf and leaf.endswith(".h")
        data = z.read(name)
        (header_dir / leaf).write_bytes(data)
        header_hashes[leaf] = hashlib.sha256(data).hexdigest()
assert len(header_hashes) == 19 and "Flutter.h" in header_hashes
archive.unlink()
baseline = source / "EditorUIImageHandler.m"
checks = {
    baseline: "b67af1ff944e996996934ffa683fce3571946dbf",
    source / "FIConvertUtils.m": "051d9bed21464ae172d87c9646e856603b248cf1",
    header / "EditorUIImageHandler.h": "aa40670ac15caf25637e4b8817cb3ea7ed93fe98",
    header / "FIConvertUtils.h": "ae110b13bfa200c1ef291de99ae00a8e01f82d84",
}
for path, expected in checks.items():
    assert run(["git", "hash-object", path]).strip() == expected, path
base_text = baseline.read_text()
needle = "            [self mixImage:(FIMixImageOption *) option];"
assert base_text.count(needle) == 1
candidate_text = base_text.replace(needle,
    "            @autoreleasepool {\n"
    "                [self mixImage:(FIMixImageOption *) option];\n"
    "            }")
candidate = temp / "EditorUIImageHandler-candidate.m"
candidate.write_text(candidate_text)
(receipt / "candidate.diff").write_text(
    run(["diff", "-u", baseline, candidate], check=False))
assert candidate_text.replace("            @autoreleasepool {\n"
    "                [self mixImage:(FIMixImageOption *) option];\n"
    "            }", needle) == base_text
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
app_ids = {}
executables = {}
for variant, handler_source in [("baseline", baseline), ("candidate", candidate)]:
    bundle_id = f"org.fluttercandies.imageeditor.memoryprobe.{variant}"
    app_ids[variant] = bundle_id
    app = temp / f"{variant}.app"
    app.mkdir()
    with (app / "Info.plist").open("wb") as f:
        plistlib.dump({"CFBundleIdentifier": bundle_id,
            "CFBundleExecutable": "Probe", "CFBundlePackageType": "APPL",
            "CFBundleName": "Image Editor Memory Probe", "CFBundleVersion": "1",
            "CFBundleShortVersionString": "1.0", "MinimumOSVersion": "15.0",
            "CFBundleSupportedPlatforms": ["iPhoneSimulator"],
            "LSRequiresIPhoneOS": True, "UIDeviceFamily": [1, 2],
            "UILaunchScreen": {}, "UIApplicationSceneManifest": {
                "UIApplicationSupportsMultipleScenes": False,
                "UISceneConfigurations": {"UIWindowSceneSessionRoleApplication": [
                    {"UISceneConfigurationName": "Probe Configuration",
                     "UISceneClassName": "UIWindowScene",
                     "UISceneDelegateClassName": "ProbeSceneDelegate"}]}}}, f)
    run(["xcrun", "--sdk", "iphonesimulator", "clang", "-fobjc-arc",
        "-arch", arch, "-mios-simulator-version-min=15.0", "-isysroot", sdk,
        "-I", header, "-F", framework_root,
        pathlib.Path(__file__).with_name("Probe.m"), handler_source,
        source / "FIConvertUtils.m",
        "-framework", "UIKit", "-framework", "Foundation", "-framework", "CoreGraphics", "-framework", "CoreImage",
        "-framework", "ImageIO", "-framework", "MobileCoreServices",
        "-o", app / "Probe"], timeout=180, log=f"compile-{variant}.log")
    run(["codesign", "--force", "--sign", "-", app], timeout=30)
    executables[variant] = digest(app / "Probe")
    run(["xcrun", "simctl", "install", udid, app], timeout=60)

results = {}
for variant, layers in [("baseline",12),("candidate",12),
                        ("candidate",24),("baseline",24)]:
    bundle_id = app_ids[variant]
    label = f"{variant}-{layers}"
    data = pathlib.Path(run(["xcrun", "simctl", "get_app_container",
        udid, bundle_id, "data"]).strip()) / "Documents"
    for name in ["report.json", "result.png"]:
        (data / name).unlink(missing_ok=True)
    log = run(["xcrun", "simctl", "launch", "--terminate-running-process",
        "--console", udid, bundle_id, str(layers)], timeout=180,
        log=f"run-{label}.log")
    assert "MIX_MEMORY_PROBE_OK" in log, f"Missing success marker {label}"
    report = json.loads((data / "report.json").read_text())
    assert report["layers"] == layers and report["size"] == 2048
    samples = report["samples"]
    assert [x["iteration"] for x in samples if x["phase"] == "before_mix"] == list(range(1,layers+1))
    assert [x["iteration"] for x in samples if x["phase"] == "after_mix"] == list(range(1,layers+1))
    assert all(x["phys_footprint"] > 0 and x["resident_size"] > 0 for x in samples)
    report["output_sha256"] = digest(data / "result.png")
    report["output_bytes"] = (data / "result.png").stat().st_size
    (receipt / f"{label}.json").write_text(json.dumps(report, indent=2)+"\n")
    results[label] = report
    print(label, "hash",report["output_sha256"], flush=True)

summary = {"source_git_blobs": {str(k.relative_to(repo)): v for k,v in checks.items()},
    "candidate_sha256": digest(candidate),
    "flutter_header_engine": engine, "flutter_header_archive_sha256": expected_archive,
    "flutter_header_hashes": header_hashes, "xcode": xcode, "architecture":arch,
    "executable_sha256":executables, "peak_definition":"max sampled before/after native mix calls and after handle; not continuous peak",
    "runtime":runtime, "device_name":device["name"], "comparisons":[]}
for layers in (12,24):
    a,b=results[f"baseline-{layers}"],results[f"candidate-{layers}"]
    assert a["output_sha256"] == b["output_sha256"], "Output bytes differ"
    def stats(r):
        rows=r["samples"]
        start=next(x for x in rows if x["phase"]=="before_handle")
        during=[x for x in rows if x["phase"] in ("before_mix","after_mix","after_handle")]
        return {"start":start["phys_footprint"],"max":max(x["phys_footprint"] for x in during),
            "delta":max(x["phys_footprint"] for x in during)-start["phys_footprint"],
            "resident_max":max(x["resident_size"] for x in during)}
    summary["comparisons"].append({"layers":layers,"output_sha256":a["output_sha256"],
        "baseline":stats(a),"candidate":stats(b)})
(receipt / "summary.json").write_text(json.dumps(summary,indent=2)+"\n")
print(json.dumps(summary["comparisons"],indent=2),flush=True)
# Preserve measurements even when the experiment does not support the hypothesis.
for bundle_id in app_ids.values():
    run(["xcrun", "simctl", "uninstall", udid, bundle_id], timeout=30, check=False)
shutil.rmtree(temp)
