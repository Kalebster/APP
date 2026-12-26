#!/bin/bash
# After the interface tests: reads from the simulator's log the touches that reached the app's window
# (IronFlow/App/TouchLog.swift) and shows them beside the gestures of the tests (ci/touches.py).
set -euo pipefail
mkdir -p build/diagnostics
xcrun simctl spawn "$SIMULATOR_UDID" log show --last 100m --style ndjson \
  --predicate 'subsystem == "br.com.fiolift.app" AND category == "interface-test-touches"' \
  > build/diagnostics/touches.ndjson
python3 ci/touches.py build/ui-test.log build/diagnostics/touches.ndjson
