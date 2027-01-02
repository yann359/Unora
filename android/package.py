"""Verify both output variants with the SDK tools before upload."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

out = Path("dist")
out.mkdir(exist_ok=True)
base = Path("app/build/outputs/apk/release")
tools = Path(os.environ["ANDROID_HOME"]) / "build-tools/36.0.0"
metadata = json.loads((base / "output-metadata.json").read_text())
assert metadata["applicationId"] == "app.unora.music"
seen = set()
certs = set()
for item in metadata["elements"]:
    apk = base / item["outputFile"]
    abi = next((f["value"] for f in item["filters"] if f["filterType"] == "ABI"), "universal")
    if abi not in {"arm64-v8a", "universal"}:
        continue
    version, build = item["versionName"], item["versionCode"]
    tag = os.environ.get("GITHUB_REF_NAME", "")
    if tag.startswith("android-v"):
        assert tag == "android-v" + version
    name = f"Unora-Android-v{version}-Build{build}-{abi}.apk"
    details = subprocess.check_output([tools/"aapt","dump","badging",apk], text=True)
    for value in ["name='app.unora.music'", f"versionCode='{build}'", f"versionName='{version}'",
                  "sdkVersion:'26'", "launchable-activity: name='app.unora.music.MainActivity'"]:
        assert value in details, value
    assert "application-debuggable" not in details
    signatures = subprocess.check_output([tools/"apksigner","verify","--verbose","--print-certs",apk], text=True)
    certs.add(next(line for line in signatures.splitlines() if "certificate SHA-256 digest:" in line))
    with zipfile.ZipFile(apk) as z:
        assert z.testzip() is None
        assert "assets/ThirdPartyNotices.txt" in z.namelist()
        archs = {n.split("/")[1] for n in z.namelist() if n.endswith("/libunora.so")}
        assert archs == ({"arm64-v8a","armeabi-v7a","x86_64","x86"} if abi=="universal" else {abi})
        assert not any(n.endswith((".jks",".keystore",".pem")) for n in z.namelist())
    shutil.copyfile(apk,out/name)
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    (out/(name+".sha256")).write_text(f"{digest}  {name}\n")
    print(name,apk.stat().st_size,digest)
    seen.add(abi)
assert len(seen)==2 and len(certs)==1
(out/"BUILD.txt").write_text(os.environ["GITHUB_SHA"]+"\nEphemeral Android debug certificate\n"+certs.pop()+"\n")
shutil.copyfile("build/notices/ThirdPartyNotices.txt",out/"ThirdPartyNotices.txt")
