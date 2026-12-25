import glob, json, os, re, subprocess, tarfile, zipfile
nd = glob.glob("logs/**/touches.ndjson", recursive=True)[0]
print("=== TOQUES")
for l in open(nd, errors="replace"):
    try: e = json.loads(l)
    except ValueError: continue
    if "2026-12-25 08:43:1" <= e.get("timestamp", "") <= "2026-12-25 08:43:43" and str(e.get("eventMessage", "")).startswith("Toque|"):
        print(e["timestamp"], e["eventMessage"])
print("=== SISTEMA, tamanho")
log = glob.glob("logs/**/simulator-system.log", recursive=True)[0]
out = open("janela.log", "w")
n = 0
for l in open(log, errors="replace"):
    if "2026-12-25 08:43:2" <= l[:20] < "2026-12-25 08:43:36" and "IronFlow" in l[:80]:
        out.write(l); n += 1
out.close(); print(n)
print("=== APP 08:43:26,8 a 08:43:33")
k = 0
for l in open("janela.log"):
    if "2026-12-25 08:43:26.8" <= l[:23] <= "2026-12-25 08:43:33" and k < 700:
        print(l[:330].rstrip()); k += 1
print("=== HIERARQUIA")
for t in glob.glob("results/**/*.t*gz", recursive=True) + glob.glob("results/**/*.tar", recursive=True):
    tarfile.open(t).extractall("results/x", filter="data")
for f in glob.glob("results/**/Data/data.*", recursive=True):
    raw = open(f, "rb").read()
    if raw[:4] == b"\x28\xb5\x2f\xfd":
        raw = subprocess.run(["zstd", "-dcq", f], capture_output=True).stdout
    if b"metric.editor.save" in raw and b"Element subtree" in raw:
        print(f, len(raw)); print(raw.decode("utf8", "replace")[:14000]); break
