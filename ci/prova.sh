#!/bin/bash
# Temporary, only on the branch prova-1b2: one round of tests. prova.sh <name> <seconds> <tests...>
name="$1"; limit="$2"; shift 2
only=(); for test in "$@"; do only+=("-only-testing:$test"); done
rm -rf build/TestResults.xcresult build/screenshots; : > /tmp/iron-titulo.txt; : > /tmp/iron-janela.txt
perl -e 'alarm shift; exec @ARGV' "$limit" xcodebuild test-without-building -project IronFlow.xcodeproj -scheme IronFlow \
  -configuration Debug -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -derivedDataPath "$DERIVED_DATA_PATH" \
  -resultBundlePath build/TestResults.xcresult "${only[@]}" CODE_SIGNING_ALLOWED=NO > "build/$name.log" 2>&1
echo "======== RODADA $name: $(grep -c "' passed (" "build/$name.log") passaram, $(grep -c "' failed (" "build/$name.log") falharam"
grep -E "' (passed|failed|skipped) \(|error: -\[|^MEDIDA\||^TITULO\||^DUO\||^ARVORE\||^PASSO\||✘|✔" "build/$name.log" | cut -c1-3000
[ "$(grep -c "' \(passed\|failed\) (" "build/$name.log")" = 0 ] && tail -n 40 "build/$name.log" | cut -c1-600
for file in titulo janela; do [ -s "/tmp/iron-$file.txt" ] && { echo "--- $file"; head -n 400 "/tmp/iron-$file.txt"; }; done
RESULT_BUNDLE_PATH=build/TestResults.xcresult ci/export-screenshots.sh > /dev/null 2>&1
mkdir -p build/imagens
for png in build/screenshots/*.png; do
  [ -f "$png" ] || continue
  sips -Z 1000 -s format jpeg -s formatOptions 45 "$png" --out "build/imagens/$name--$(basename "$png" .png).jpg" > /dev/null 2>&1
done
exit 0
