#!/bin/bash
# Temporary, only on the branch prova-respostas: one round of tests. prova.sh <name> <seconds> <iterations> <tests...>
name="$1"; limit="$2"; times="$3"; shift 3
only=(); for test in "$@"; do only+=("-only-testing:IronFlowUITests/$test"); done
[ "$times" -gt 1 ] && only+=(-test-iterations "$times")
rm -f /tmp/iron-*.txt
perl -e 'alarm shift; exec @ARGV' "$limit" xcodebuild test-without-building -project IronFlow.xcodeproj -scheme IronFlow \
  -configuration Debug -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" -derivedDataPath "$DERIVED_DATA_PATH" \
  "${only[@]}" CODE_SIGNING_ALLOWED=NO > "build/$name.log" 2>&1
echo "======== RODADA $name: $(grep -c "' passed (" "build/$name.log") passaram, $(grep -c "' failed (" "build/$name.log") falharam, $(grep -c "App animations complete notification not received" "build/$name.log") esperas de 60 s"
grep -E "' (passed|failed) \(|error: -\[|^MEDIDA\||^LISTA\|" "build/$name.log" | cut -c1-420
[ "$(grep -c "' \(passed\|failed\) (" "build/$name.log")" = 0 ] && tail -n 25 "build/$name.log"
grep -hE "^PONTO\|" "build/$name.log" | sort | uniq -c | cut -c1-500
for file in swipes frames; do [ -f "/tmp/iron-$file.txt" ] && { echo "--- $file"; cat "/tmp/iron-$file.txt"; }; done
grep -E "^IMAGEM\|" "build/$name.log" >> build/imagens.txt
exit 0
