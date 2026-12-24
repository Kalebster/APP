"""Temporary, only on prova-rolagem-27: the calls of the main thread in each scrolling with a frame 60 ms late or more."""
import re
import sys

def show(node, depth, total):
    for name, child in sorted(node["next"].items(), key=lambda item: -item[1]["count"]):
        if child["count"] < max(2, total * 0.2):
            continue
        print(f"{'  ' * min(depth, 60)}{child['count']} {name[:170]}")
        show(child, depth + 1, total)

def finish(header, samples, late):
    if late < 60 or not samples:
        return
    print("----", header, f"| maior atraso {late:.0f} ms, {len(samples)} amostras em", ", ".join(sorted({f"{when // 50 * 50}" for when, _ in samples}, key=int)), "ms")
    root = {"count": 0, "next": {}}
    for _, frames in samples:
        node = root
        for name in reversed(frames):
            node = node["next"].setdefault(name, {"count": 0, "next": {}})
            node["count"] += 1
    # The part common to every sample says nothing: the tree starts where they part.
    node, skipped = root, 0
    while len(node["next"]) == 1:
        name, only = next(iter(node["next"].items()))
        if only["count"] < len(samples):
            break
        node, skipped = only, skipped + 1
        last = name
        if skipped > 200:
            break
    print(f"  ({skipped} chamadas em comum, a última: {last[:170] if skipped else '-'})")
    show(node, 1, len(samples))

header, samples, late = None, [], 0
for line in open(sys.argv[1], errors="replace"):
    line = line.rstrip("\n")
    if line.startswith("ROLAGEM"):
        if header:
            finish(header, samples, late)
        header, samples, late = line, [], 0
    elif line.startswith("    atraso de"):
        late = max(late, float(re.search(r"atraso de (\d+)", line).group(1)))
    elif line.startswith("  AMOSTRA"):
        when, _, chain = line.partition(": ")
        samples.append((int(re.search(r"AMOSTRA (\d+)", when).group(1)), chain.split(" < ")))
if header:
    finish(header, samples, late)
