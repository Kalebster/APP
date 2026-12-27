#!/bin/bash
# Temporary, only on the branch prova-1b2: one round of tests. prova.sh <name> <seconds> <tests...>
name="$1"; limit="$2"; shift 2
only=(); for test in "$@"; do only+=("-only-testing:$test"); done
rm -rf build/TestResults.xcresult build/screenshots; : > /tmp/iron-titulo.txt; : > /tmp/iron-janela.txt
what=(-project IronFlow.xcodeproj -scheme IronFlow -configuration Debug -derivedDataPath "$DERIVED_DATA_PATH" CODE_SIGNING_ALLOWED=NO)
[ -n "$XCTESTRUN" ] && what=(-xctestrun "$XCTESTRUN")
perl -e 'alarm shift; exec @ARGV' "$limit" xcodebuild test-without-building "${what[@]}" \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -resultBundlePath build/TestResults.xcresult "${only[@]}" > "build/$name.log" 2>&1
echo "======== RODADA $name: $(grep -c "' passed (" "build/$name.log") passaram, $(grep -c "' failed (" "build/$name.log") falharam"
grep -E "' (passed|failed|skipped) \(|error: -\[|^MEDIDA\||^TITULO\||^DUO\||^ARVORE\||^PASSO\||✘|✔" "build/$name.log" | cut -c1-3000
[ "$(grep -c "' \(passed\|failed\) (" "build/$name.log")" = 0 ] && tail -n 40 "build/$name.log" | cut -c1-600
python3 - "build/$name.log" <<'PY'
import re, sys
before = None
for line in open(sys.argv[1], errors="replace"):
    found = re.search(r"t =\s+([\d.]+)s (.*)", line)
    if not found: continue
    now = float(found[1])
    if before and now - before[0] > 12: print(f"ESPERA|{now - before[0]:.0f} s|{before[1][:160]}|depois: {found[2][:160]}")
    before = (now, found[2])
PY
for file in titulo janela; do [ -s "/tmp/iron-$file.txt" ] && { echo "--- $file"; head -n 400 "/tmp/iron-$file.txt"; }; done
RESULT_BUNDLE_PATH=build/TestResults.xcresult ci/export-screenshots.sh > /dev/null 2>&1
mkdir -p build/imagens
for png in build/screenshots/*.png; do
  [ -f "$png" ] || continue
  sips -Z 1000 -s format jpeg -s formatOptions 45 "$png" --out "build/imagens/$name--$(basename "$png" .png).jpg" > /dev/null 2>&1
done
exit 0
