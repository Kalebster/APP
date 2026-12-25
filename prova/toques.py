import glob, sys
sys.path.insert(0, "ci")
import touches as t
root = sys.argv[1]
log = glob.glob(root + "/**/ui-test.log", recursive=True)[0]
nd = glob.glob(root + "/**/touches.ndjson", recursive=True)[0]
tests = t.finished_tests(log); found = t.arrived_touches(nd)
f = lambda d: d.strftime("%H:%M:%S.%f")[:-3]
print("linhas", len(found), "de", f(found[0][0]), "a", f(found[-1][0]))
for test in tests:
    rows = list(zip(test["gestures"], t.arrivals(test["gestures"], test["end"], found)))
    real = [r for r in rows if not r[0][2].startswith("Type ")]
    miss = [r for r in real if not any(x[1] == "began" for x in r[1])]
    inside = [x for x in found if test["start"] <= x[0] <= test["end"]]
    print(f"{test['name']}: {f(test['start'])} a {f(test['end'])}; {len(real)} gestos, {len(miss)} sem registro, {sum(x[1]=='began' for x in inside)} toques no registro")
    for g, _ in [m for m in miss if '"OK"' not in m[0][2]][:6]:
        near = [x for x in found if abs((x[0] - g[0]).total_seconds()) < 4]
        print("   ", f(g[0]), g[2][:70], "| perto:", "; ".join(f"{(x[0]-g[0]).total_seconds():+.2f} {x[1]}" for x in near[:8]) or "nada em 4 s")
