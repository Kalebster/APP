#!/bin/bash
# Compares the screenshots of this job (build/screenshots) with those of the last main and, for each screen that
# changed, draws before, now and the reference of the prototype (ci/compare_screenshots.swift), in
# build/comparison; the list goes to the run summary (ci/screenshots.py). Only a report: a screen that changed never
# fails the job. Only the images of the screens of this job are downloaded, from the main/ folder of the
# ci-screenshots branch and from ci-prototipo.
set -euo pipefail
if [ -z "$(find build/screenshots -name '*.png' -print -quit 2>/dev/null)" ]; then
  echo "No screenshots to compare."
  exit 0
fi
work="$RUNNER_TEMP/comparison"
mkdir -p "$work" build/comparison
python3 ci/screenshots.py names build/screenshots > "$work/names.txt"
url="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
# fetch BRANCH FOLDER: the images of FOLDER with the names of this job, and its info.json when it has one.
fetch() {
  git clone -q --depth 1 --filter=blob:none --no-checkout --branch "$1" "$url" "$work/$1"
  git -C "$work/$1" ls-tree --name-only HEAD "$2/" > "$work/$1.tree"
  python3 - "$2" "$work/names.txt" "$work/$1.tree" > "$work/$1.wanted" <<'PY'
import sys
folder, names, tree = sys.argv[1], open(sys.argv[2]).read().split(), open(sys.argv[3]).read().splitlines()
wanted = {f"{folder}/info.json"} | {f"{folder}/{name}.png" for name in names} | {f"{folder}/{name.removesuffix('-ios26')}.png" for name in names}
print("\n".join(path for path in tree if path in wanted))
PY
  # A sparse checkout asks for all of its images at once; naming them in a checkout would ask one by one.
  if [ -s "$work/$1.wanted" ]; then
    sed 's#^#/#' "$work/$1.wanted" | git -C "$work/$1" sparse-checkout set --no-cone --stdin
    git -C "$work/$1" checkout -q "$1"
  fi
  echo "$1: $(wc -l < "$work/$1.wanted") files of $2/"
}
fetch ci-screenshots main
fetch ci-prototipo prototipo
title="$(python3 ci/screenshots.py title "$work/ci-screenshots/main/info.json")"
xcrun swiftc -O -parse-as-library ci/compare_screenshots.swift -o "$work/compare-screenshots"
"$work/compare-screenshots" build/screenshots "$work/ci-screenshots/main" "$work/ci-prototipo/prototipo" \
  ci/comparison-masks.json build/comparison "$title"
python3 ci/screenshots.py summary build/comparison/comparison.json --title "$title"
