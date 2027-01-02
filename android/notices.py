"""Collect license text for the actual Go packages linked into the native host."""
import json
import os
import pathlib
import subprocess

root = pathlib.Path(__file__).resolve().parents[1]
raw = subprocess.check_output(
    ["go", "list", "-deps", "-json", "./android/backend"], cwd=root, text=True, env={**os.environ, "GOOS": "android", "GOARCH": "arm64", "CGO_ENABLED": "1"}
)
decoder = json.JSONDecoder()
modules = {}
while raw.strip():
    package, end = decoder.raw_decode(raw.lstrip())
    raw = raw.lstrip()[end:]
    module = package.get("Module", {})
    if module.get("Dir") and not module.get("Main"):
        modules[module["Path"]] = module

goroot = pathlib.Path(subprocess.check_output(["go", "env", "GOROOT"], text=True).strip())
parts = ["Unora Android — third-party license notices\n", "Go runtime\n", (goroot / "LICENSE").read_text()]
for name, module in sorted(modules.items()):
    directory = pathlib.Path(module["Dir"])
    licenses = sorted(p for p in directory.iterdir() if p.is_file() and
                      p.name.upper().startswith(("LICENSE", "COPYING", "NOTICE", "COPYRIGHT")))
    parts.append(f"\n{'=' * 72}\n{name} {module.get('Version', '')}\n")
    if not licenses:
        raise SystemExit(f"Missing license text for linked module: {name}")
    for license_file in licenses:
        parts.extend([f"\n--- {license_file.name} ---\n", license_file.read_text(encoding="utf-8", errors="replace")])
parts.append((root / "THIRD_PARTY_NOTICES.md").read_text())
parts.append((root / "LICENSE").read_text())
parts.append("Android build adapted from guohuiyuan/go-music-dl 848e9e3 (AGPL-3.0). AndroidX, Jetpack Compose, Media3, Kotlin, Coroutines, Coil, ZXing, OkHttp and Okio are distributed under Apache License 2.0.")
parts.append((root / "android/Apache-2.0.txt").read_text())
target = root / "android/build/notices/ThirdPartyNotices.txt"
target.parent.mkdir(exist_ok=True,parents=True)
for bundled in sorted((root / "internal/web/templates/static/vendor/licenses").iterdir()):
    if bundled.is_file():
        parts.extend([f"\n--- {bundled.name} ---\n", bundled.read_text(encoding="utf-8")])
target.write_text("\n".join(parts), encoding="utf-8")
print(f"Collected license text for {len(modules)} linked modules")
