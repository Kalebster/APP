import glob, sys, json
nd = glob.glob(sys.argv[1] + "/**/touches.ndjson", recursive=True)[0]
print("INICIO")
for l in open(nd, errors="replace"):
    try: e = json.loads(l)
    except ValueError: continue
    if "eventMessage" in e and str(e["eventMessage"]).startswith("Toque|"): print("NDJ", json.dumps({"timestamp": e["timestamp"], "eventMessage": e["eventMessage"]}, ensure_ascii=False))
