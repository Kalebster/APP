#!/usr/bin/env python3
"""The numbers of the performance test with 3 years of training (PerformanceUITests), for the job
"Desempenho com 3 anos".

The app, launched by that test with -ui-perf, writes each moment it measured to its log, in the
subsystem com.ironflow.app and the category performance (IronFlow/App/PerformanceTrace.swift):

  Medição|<moment>|<milliseconds>                       the opening, the Início and the Histórico from
                                                          their tabs, the ✓ of a set, a keystroke;
  Rolagem|<screen>|<milliseconds late>|<milliseconds>  one scrolling: the time its frames came late and
                                                          the time it lasted.

This script reads the simulator's log of the run (log show --style ndjson), writes a table with the
median and the slowest of each moment and the frames late per second of scrolling of each screen, and
fails when a median, or the frames late of a screen, is above twice its limit, or when a moment was not
measured. Between the limit and twice the limit it only warns: the CI's simulator is slower than an
iPhone, and the limits are the iPhone's.

Only the standard library is used.
"""

import argparse
import json
import os
import statistics
import sys

# The limits approved for the stage, in milliseconds, in the order of the table.
LIMITS = {
    "Abertura": 1500,
    "Início": 300,
    "Histórico": 300,
    "✓": 50,
    "Tecla": 50,
}
# Frames late, in milliseconds per second of scrolling.
SCROLL_LIMIT = 5
SCROLL_SCREENS = ["Início", "Histórico"]
FAIL_FACTOR = 2


def messages(path):
    """The text of every entry of the log, skipping lines that are not entries."""
    with open(path, errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            message = entry.get("eventMessage") if isinstance(entry, dict) else None
            if isinstance(message, str):
                yield message


def read(path):
    moments, scrolls = {}, {}
    for message in messages(path):
        fields = message.split("|")
        try:
            if fields[0] == "Medição" and len(fields) == 3:
                moments.setdefault(fields[1], []).append(float(fields[2]))
            elif fields[0] == "Rolagem" and len(fields) == 4:
                scrolls.setdefault(fields[1], []).append((float(fields[2]), float(fields[3])))
        except ValueError:
            continue
    return moments, scrolls


def number(value):
    return f"{value:,.1f}".replace(",", " ").replace(".", ",").replace(" ", ".")


def status(value, limit):
    if value <= limit:
        return "dentro do limite"
    if value <= limit * FAIL_FACTOR:
        return "acima do limite (aviso)"
    return f"acima de {FAIL_FACTOR}× o limite (falha)"


def report(moments, scrolls):
    problems, rows = [], []
    for moment, limit in LIMITS.items():
        values = moments.get(moment, [])
        if not values:
            problems.append(f"{moment}: nenhuma medida no log.")
            rows.append(f"| {moment} | 0 | — | — | {limit} ms | não medido (falha) |")
            continue
        median = statistics.median(values)
        state = status(median, limit)
        if median > limit * FAIL_FACTOR:
            problems.append(f"{moment}: mediana de {number(median)} ms, acima de {FAIL_FACTOR}× o limite de {limit} ms.")
        rows.append(f"| {moment} | {len(values)} | {number(median)} ms | {number(max(values))} ms | {limit} ms | {state} |")
    scroll_rows = []
    for screen in SCROLL_SCREENS:
        entries = scrolls.get(screen, [])
        duration = sum(seconds for _, seconds in entries)
        if not entries or duration <= 0:
            problems.append(f"Rolagem do {screen}: nenhuma medida no log.")
            scroll_rows.append(f"| {screen} | 0 | — | — | {SCROLL_LIMIT} ms/s | não medido (falha) |")
            continue
        late = sum(ms for ms, _ in entries)
        ratio = late / (duration / 1000)
        state = status(ratio, SCROLL_LIMIT)
        if ratio > SCROLL_LIMIT * FAIL_FACTOR:
            problems.append(f"Rolagem do {screen}: {number(ratio)} ms atrasados por segundo, acima de {FAIL_FACTOR}× o limite de {SCROLL_LIMIT}.")
        scroll_rows.append(
            f"| {screen} | {len(entries)} | {number(duration / 1000)} s | {number(late)} ms | {number(ratio)} ms/s (limite {SCROLL_LIMIT}) | {state} |"
        )

    lines = [
        "## Desempenho com 3 anos de treino",
        "",
        "624 treinos (4 por semana), 14.560 séries e um peso por semana, num armazenamento em disco, no simulador do iPhone 17. "
        f"O job falha só acima de {FAIL_FACTOR}× o limite: o simulador do CI é mais lento que um iPhone.",
        "",
        "| Momento | Medidas | Mediana | Mais lenta | Limite | Situação |",
        "|---|---|---|---|---|---|",
        *rows,
        "",
        "| Rolagem | Rolagens | Tempo rolando | Atraso dos quadros | Atraso por segundo | Situação |",
        "|---|---|---|---|---|---|",
        *scroll_rows,
        "",
    ]
    if problems:
        lines += ["**Problemas:**", "", *(f"- {problem}" for problem in problems), ""]
    else:
        lines.append(f"Todas as medianas e rolagens até {FAIL_FACTOR}× o limite.")
        lines.append("")
    return "\n".join(lines), problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("log", help="the simulator's log, from log show --style ndjson")
    parser.add_argument("--output", required=True, help="where to write the numbers as JSON")
    args = parser.parse_args()
    try:
        moments, scrolls = read(args.log)
    except OSError as error:
        print(f"::error::The simulator's log could not be read: {error.strerror}")
        sys.exit(1)
    text, problems = report(moments, scrolls)
    with open(args.output, "w") as f:
        json.dump({"moments": moments, "scrolls": scrolls, "problems": problems}, f, indent=2, ensure_ascii=False)
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write(text + "\n")
    for problem in problems:
        print(f"::error::{problem}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
