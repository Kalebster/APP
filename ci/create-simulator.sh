#!/bin/bash
# Makes sure there is one simulator DEVICE_NAME ("iPhone 13 mini") with iOS IOS_VERSION, creating it when the
# machine does not have it, and names it in SIMULATOR_DESTINATION for the next steps (ci/build-for-testing.sh and
# ci/boot-simulator.sh). The runtime is the one of that iOS that takes the device: the same iOS can have two, as
# 27.2 has one of its own for the iPhone Duo. An iOS the machine does not have is downloaded from Apple first, by Xcode
# (the 27.3 of the iPhone Duo, which 27.2 never opens: 98 s in run 52051237964).
set -euo pipefail
if [ "$(xcrun simctl list runtimes | grep -cF "iOS $IOS_VERSION (")" = 0 ]; then
  echo "Downloading iOS $IOS_VERSION"
  xcodebuild -downloadPlatform iOS -buildVersion "$IOS_VERSION" 2>&1 | tr '\r' '\n' | tail -n 5
fi
xcrun simctl list runtimes --json > "$RUNNER_TEMP/runtimes.json"
xcrun simctl list devices available --json > "$RUNNER_TEMP/devices.json"
xcrun simctl list devicetypes --json > "$RUNNER_TEMP/devicetypes.json"
found="$(python3 - "$RUNNER_TEMP" "$DEVICE_NAME" "$IOS_VERSION" <<'PY'
import json, os, sys
folder, name, version = sys.argv[1:]
def read(file):
    with open(os.path.join(folder, file)) as f:
        return json.load(f)
types = [t["identifier"] for t in read("devicetypes.json")["devicetypes"] if t.get("name") == name]
runtimes = [
    r["identifier"] for r in read("runtimes.json")["runtimes"]
    if r.get("isAvailable") and r.get("version") == version and r.get("name", "").startswith("iOS ")
    and any(t.get("identifier") in types for t in r.get("supportedDeviceTypes", []))
]
if len(types) != 1 or len(runtimes) != 1:
    print(f"::error::Expected one device type {name} and one iOS {version} runtime for it, found {types} and {runtimes}.", file=sys.stderr)
    sys.exit(1)
existing = sum(d.get("name") == name for d in read("devices.json")["devices"].get(runtimes[0], []))
print(types[0], runtimes[0], existing)
PY
)"
read -r type runtime existing <<< "$found"
if [ "$existing" = "0" ]; then
  echo "Creating $DEVICE_NAME on $runtime"
  xcrun simctl create "$DEVICE_NAME" "$type" "$runtime"
else
  echo "$DEVICE_NAME already on $runtime ($existing)"
fi
echo "SIMULATOR_DESTINATION=platform=iOS Simulator,arch=arm64,name=$DEVICE_NAME,OS=$IOS_VERSION" >> "$GITHUB_ENV"
