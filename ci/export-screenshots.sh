#!/bin/bash
# Exports the attachments of the interface tests (RESULT_BUNDLE_PATH) to build/screenshots, with their
# readable names. Used by the interface test jobs of ios-ci.yml.
set -euo pipefail
if [ ! -d "$RESULT_BUNDLE_PATH" ]; then
  echo "No result bundle found; skipping screenshot export."
  exit 0
fi
mkdir -p build/screenshots
xcrun xcresulttool export attachments \
  --path "$RESULT_BUNDLE_PATH" \
  --output-path build/screenshots
# Give exported files their readable attachment names when the manifest provides them.
# Name clashes get a numeric suffix (never overwrite) and the manifest is kept in sync.
python3 - <<'PY'
import json, os
# Characters upload-artifact rejects in file names (failure attachments are named like
# 'Debug description for `"Push" NavigationBar`'), plus the path separators.
invalid = '":<>|*?\r\n/\\'
folder = "build/screenshots"
manifest_path = os.path.join(folder, "manifest.json")
if not os.path.exists(manifest_path):
    print("No manifest.json; keeping exported file names.")
    raise SystemExit(0)
with open(manifest_path) as f:
    manifest = json.load(f)
for test in manifest:
    for attachment in test.get("attachments", []):
        exported = attachment.get("exportedFileName")
        readable = attachment.get("suggestedHumanReadableName")
        if not exported or not readable:
            continue
        readable = "".join("_" if c in invalid else c for c in readable)
        source = os.path.join(folder, exported)
        if not os.path.exists(source):
            print(f"Missing exported file: {exported}")
            continue
        # Suggested names may lack the file extension (e.g. "1-tab.home_0_<id>.root").
        extension = os.path.splitext(exported)[1]
        if extension and not readable.endswith(extension):
            readable += extension
        stem, ext = os.path.splitext(readable)
        target, n = readable, 2
        while os.path.exists(os.path.join(folder, target)):
            target, n = f"{stem}-{n}{ext}", n + 1
        os.rename(source, os.path.join(folder, target))
        attachment["exportedFileName"] = target
with open(manifest_path, "w") as f:
    json.dump(manifest, f, indent=2)
PY
ls -la build/screenshots
