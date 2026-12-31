"""Only in the branch prova-revisao: groups the lines the app wrote to its log (-ui-perf) and shows each moment, and the
memory beside the marks of the test."""
import json, re, statistics, sys, os
moments, notes = {}, []
with open(sys.argv[1]) as f:
    for line in f:
        try: event = json.loads(line)
        except ValueError: continue
        text = event.get("eventMessage", "")
        parts = text.split("|")
        if parts[0] == "Medição" and len(parts) == 3: moments.setdefault(parts[1], []).append(float(parts[2]))
        elif parts[0] == "Rolagem" and len(parts) == 4: moments.setdefault("Rolagem " + parts[1] + " (ms atrasados por s)", []).append(float(parts[2]) / max(float(parts[3]) / 1000, 0.001))
        elif parts[0] == "Nota": notes.append(text)
for name in sorted(moments):
    values = moments[name]
    print(f"MEDIDA|{name}|{len(values)} vezes|mediana {statistics.median(values):.1f}|maior {max(values):.1f}|todas {' '.join(f'{v:.0f}' for v in values[:14])}")
for note in notes: print(note)
marks_path, memory_path = "/tmp/ironflow-revisao/marcas.log", "build/diagnostics/memory.log"
if os.path.exists(marks_path) and os.path.exists(memory_path):
    def mb(text):
        m = re.match(r"([\d.]+)([KMG])", text)
        return float(m[1]) * {"K": 1 / 1024, "M": 1, "G": 1024}[m[2]] if m else None
    memory = []
    for line in open(memory_path):
        p = line.split()
        if len(p) >= 2 and mb(p[1]) is not None: memory.append((int(p[0]), mb(p[1])))
    before = 0
    for line in open(marks_path):
        _, time, text = line.rstrip("\n").split("|", 2)
        time = int(time)
        now = [m for t, m in memory if t <= time][-1:]
        peak = max([m for t, m in memory if before < t <= time], default=None)
        print(f"MEMORIA|{text}|agora {now[0] if now else '?'} MB|maior desde a marca anterior {peak} MB")
        before = time
