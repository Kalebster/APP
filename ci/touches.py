#!/usr/bin/env python3
"""The taps the interface tests made beside the touches that reached the app's window, when a test fails.

In every interface test the app writes to the simulator's log each touch that reaches its window
(IronFlow/App/TouchLog.swift, category interface-test-touches):

  Toque|<phase>|<x>|<y>|<milliseconds from the touch to the app>|<the kind of view under it>

and xcodebuild's log says when the test made each gesture ("Synthesize event") and which ("Tap ..."). For
each test that failed, this script shows its last gestures with what arrived for each one: a tap that did
not arrive was lost before the app (the simulator or XCTest); one that arrived with nothing happening after it
is a defect of the app. It also counts, in every test, the gestures that did not arrive and the times XCTest waited
60 s for the end of the animations. It only reports, in the job's log and in its summary: it never changes the
result.

Only the standard library is used.
"""

import argparse
import json
import os
import re
import sys
from datetime import datetime, timedelta

CASE = re.compile(r"Test Case '-\[(\w+)\.(\w+) (\w+)\]' (started|passed|failed|skipped)")
START = re.compile(r"Start Test at (\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d+)")
ACTIVITY = re.compile(r"^\s*t =\s+([\d.]+)s(\s+)(.*?)\s*$")
FAILURE = re.compile(r"\.swift:\d+(?::\d+)?: error: ")
# Written by XCTest after 60 s waiting for the app's animations to end; it then goes on with the test.
STALL = "App animations complete notification not received"
# The gestures shown for each failed test, the last ones; and the failed tests shown.
SHOWN_GESTURES = 10
SHOWN_TESTS = 20
# The line "Synthesize event" is written before the event, so its touch comes after it; the two clocks are the
# same, and this covers their rounding.
MARGIN = timedelta(seconds=0.1)


def finished_tests(path):
    """The tests that ended: [{name, failed, error, gestures: [(time, seconds from the start, what)], end, stalls}]."""
    finished, current = [], None
    with open(path, errors="replace") as f:
        for line in f:
            case = CASE.search(line)
            if case:
                if case.group(4) == "started":
                    current = {"name": f"{case.group(2)}.{case.group(3)}", "error": None, "start": None, "gestures": [], "end": None, "stalls": 0}
                elif current is not None and current["name"].endswith(f".{case.group(3)}"):
                    finished.append({**current, "failed": case.group(4) == "failed"})
                    current = None
                parents = []
                continue
            if current is None:
                continue
            if FAILURE.search(line) and current["error"] is None:
                current["error"] = line.split(": error: ", 1)[1].strip()
            activity = ACTIVITY.match(line)
            if not activity:
                continue
            seconds, indent, text = float(activity.group(1)), len(activity.group(2)), activity.group(3)
            # Written with no indentation in the middle of a gesture: it is not the gesture.
            if text.startswith(STALL):
                current["stalls"] += 1
                continue
            start = START.match(text)
            if start:
                current["start"] = datetime.strptime(start.group(1), "%Y-%m-%d %H:%M:%S.%f").astimezone()
            if current["start"] is None:
                continue
            parents = [parent for parent in parents if parent[0] < indent]
            current["end"] = current["start"] + timedelta(seconds=seconds)
            if text == "Synthesize event":
                current["gestures"].append((current["end"], seconds, parents[-1][1] if parents else text))
            parents.append((indent, text))
    return finished


def arrived_touches(path):
    """The touches of the simulator's log, in order: [(time, phase, x, y, milliseconds, view)]."""
    touches = []
    with open(path, errors="replace") as f:
        for line in f:
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            fields = str(entry.get("eventMessage") if isinstance(entry, dict) else "").split("|")
            if len(fields) != 6 or fields[0] != "Toque":
                continue
            try:
                time = datetime.strptime(entry["timestamp"], "%Y-%m-%d %H:%M:%S.%f%z")
            except (KeyError, ValueError):
                continue
            touches.append((time, *fields[1:]))
    return sorted(touches)


def arrivals(gestures, end, touches):
    """The touches of each gesture: from it to the next one, or to a second after the end of the test."""
    limits = [gesture[0] for gesture in gestures[1:]] + [end + timedelta(seconds=1) + MARGIN]
    return [
        [touch for touch in touches if gesture[0] - MARGIN <= touch[0] < limit - MARGIN]
        for gesture, limit in zip(gestures, limits)
    ]


def cell(text):
    return str(text).replace("|", "\\|").replace("\n", " ")


def describe(what, touches):
    began = [touch for touch in touches if touch[1] == "began"]
    if began:
        parts = []
        for time, _, x, y, delay, view in began[:4]:
            parts.append(f"às {time.strftime('%H:%M:%S.%f')[:-3]} em ({x}, {y}), {delay} ms até o app, em `{view[:60]}`")
        if len(began) > 4:
            parts.append(f"mais {len(began) - 4}")
        if any(touch[1] == "cancelled" for touch in touches):
            parts.append("cancelado pelo sistema")
        return "sim: " + "; ".join(parts)
    if what.startswith("Type "):
        return "digitação (não passa pela janela)"
    return "**não chegou**"


def stalled(finished):
    """The tests in which XCTest gave up waiting for the end of the animations, so a slow test is not a mystery."""
    found = [test for test in finished if test["stalls"]]
    if not found:
        return []
    names = "; ".join(f"`{test['name']}` ({test['stalls']}×)" for test in found[:SHOWN_TESTS])
    return [f"Esperas de 60 s da ferramenta de teste, que não recebeu o fim das animações do app: {names}.", ""]


def report(finished, touches):
    failed = [test for test in finished if test["failed"]]
    lines = ["## Toques dos testes e toques que chegaram ao app", "", *stalled(finished)]
    if touches is None:
        return "\n".join(lines + ["Indisponível: o registro dos toques não foi lido do simulador.", ""])
    made = [
        (what, found) for test in finished if test["gestures"]
        for (_, _, what), found in zip(test["gestures"], arrivals(test["gestures"], test["end"], touches))
        if not what.startswith("Type ")
    ]
    missing = {}
    for what, found in made:
        if not any(touch[1] == "began" for touch in found):
            missing[what] = missing.get(what, 0) + 1
    lines += [
        f"Em {len(finished)} testes, {len(made)} gestos; {len(made) - sum(missing.values())} chegaram à janela do app"
        + (f" e {sum(missing.values())} não: " + "; ".join(f"{cell(what[:100])} ({count}×)" for what, count in sorted(missing.items())[:15]) + "." if missing else "."),
        "",
    ]
    if not failed:
        return "\n".join(lines + ["Nenhum teste falhou.", ""])
    lines += [
        f"De cada teste que falhou, os últimos {SHOWN_GESTURES} gestos e o que chegou à janela do app. "
        "Um toque que não chegou se perdeu antes do app; um que chegou sem nada acontecer depois é defeito do app. "
        "O teclado (as teclas e o OK acima dele) e os avisos do iPhone ficam em outra janela: não são registrados.",
        "",
    ]
    for test in failed[:SHOWN_TESTS]:
        lines += [f"### `{test['name']}`", ""]
        if test["error"]:
            lines += [f"`{test['error'][:400]}`", ""]
        if not test["gestures"]:
            lines += ["Nenhum gesto antes da falha.", ""]
            continue
        rows = list(zip(test["gestures"], arrivals(test["gestures"], test["end"], touches)))
        lines += ["| Tempo do teste | Hora | O gesto do teste | Chegou à janela |", "|---|---|---|---|"]
        for (time, seconds, what), found in rows[-SHOWN_GESTURES:]:
            lines.append(f"| {seconds:.2f} s | {time.strftime('%H:%M:%S.%f')[:-3]} | {cell(what[:160])} | {cell(describe(what, found))} |")
        lines += ["", f"O teste acabou às {test['end'].strftime('%H:%M:%S.%f')[:-3]}.", ""]
    if len(failed) > SHOWN_TESTS:
        lines += [f"Mais {len(failed) - SHOWN_TESTS} testes falharam.", ""]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("log", help="the log of xcodebuild with the interface tests")
    parser.add_argument("touches", help="the touches in the simulator's log, from log show --style ndjson")
    args = parser.parse_args()
    try:
        finished = finished_tests(args.log)
    except OSError as error:
        print(f"The log of the tests could not be read: {error.strerror}")
        return
    try:
        touches = arrived_touches(args.touches)
    except OSError:
        touches = None
    text = report(finished, touches)
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write(text + "\n")


if __name__ == "__main__":
    main()
