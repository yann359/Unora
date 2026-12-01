"""Select only production-startup screenshots for the public product gallery."""
import json
import shutil
import sys
from pathlib import Path

source, destination = map(Path, sys.argv[1:])
destination.mkdir(parents=True, exist_ok=True)
groups = json.loads((source / "manifest.json").read_text())
expected = {f"unora-public-{screen}-light" for screen in ("discover", "search", "library", "profile")}
written = set()
for group in groups:
    if "testBrandScreensOnRealStartup" not in group["testIdentifier"]:
        continue
    for item in group["attachments"]:
        name = item["suggestedHumanReadableName"].split("_", 1)[0]
        if name in expected and not item["isAssociatedWithFailure"]:
            shutil.copyfile(source / item["exportedFileName"], destination / (name + ".png"))
            written.add(name)
if written != expected:
    sys.exit(f"Missing production screenshots: {sorted(expected - written)}")
