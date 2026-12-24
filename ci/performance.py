#!/usr/bin/env python3
"""The numbers of the performance test with 3 years of training (PerformanceUITests), for the job
"Desempenho com 3 anos", which builds the app optimized (-O), with its test hooks.

The app, launched by that test with -ui-perf, writes each moment it measured to its log, in the
subsystem br.com.fiolift.app and the category performance (IronFlow/App/PerformanceTrace.swift):

  Medição|<moment>|<milliseconds>                       the opening, the Início and the Histórico from
                                                          their tabs, the ✓ of a set, a keystroke;
  Rolagem|<screen>|<milliseconds late>|<milliseconds>  one scrolling: the time its frames came late and
                                                          the time it lasted.

A moment's name with " · " is a part of a moment ("Histórico · Desde o começo"): a read measured apart,
shown in its own table, without a limit.

The test measures the same moments on a store without sessions, whose names end in " (sem dados)": what
the simulator and the build take by themselves, on the same machine (the openings alternate, five of
each). What the 3 years add is the median with them minus the median without data (for the scrolling,
the frames late per second with them minus without data; all of it, for a screen too short to scroll
without data). The Histórico filtered has no counterpart without data, which has no workout to filter by:
it is compared with the Histórico without data, from its tab (BASELINES).

The scrolling is measured so that a machine that stops for a moment does not decide it, and a screen that
got slower does. The Início is scrolled 6 times in each of the 5 openings (30 measures with the 3 years
and 30 without data): each of the 6 scrollings, always over the same part of the screen, counts the second
least late of the 5 openings, and the frames late per second are those of the 6 together. A slower screen is
late in all 5; a machine that stops spoils one, two or even three. An opening is one process of the app in
the log; one without exactly 6 scrollings (a swipe that stopped and went on, or two that became one) would
compare different parts of the screen, so it does not count. The Histórico is scrolled 10 times, in the last
opening, over different parts of it: its frames late per second are those of all 10 together, so a part that
got slower is never left out. Every measure of the Início is shown, one by one.

--check-samples reads the logs kept in ci/performance-samples (only the lines of the scrolling, with
nothing but the process number and the measure) and fails unless those named "passa" pass and those named
"falha" fail: so the check itself never stops noticing a screen that got slower. The two of the Início are
logs of the CI; "falha-historico-4-de-10" is the one that passes, with 4 of the 10 scrollings of the Histórico
made as late as 4 of the Início in the one that fails.

This script reads the simulator's log of the run (log show --style ndjson) and, with --migration-log,
the log of the unit test that migrates a version 8 store with 3 years (MigrationTests), which prints
"Medição|<what>|<milliseconds>". It writes a table with the median, the slowest, the median without data
and what the 3 years add to each moment, and fails when what they add is above twice the limit, or when
a moment (or the migration, when its log is given) was not measured. Between the limit and twice the
limit it only warns: the CI's simulator is slower than an iPhone, and the limits are the iPhone's. The
migration has no limit: it is only shown.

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
    "Histórico (filtro)": 300,
    "Ano": 300,
    "✓": 50,
    "Tecla": 50,
}
# Without sessions there is no workout to filter by: the Histórico filtered is compared with the
# Histórico without data, from its tab.
BASELINES = {
    "Histórico (filtro)": "Histórico",
}
# Frames late, in milliseconds per second of scrolling.
SCROLL_LIMIT = 5
SCROLL_SCREENS = ["Início", "Histórico"]
# Scrolled the same way in every opening: each scrolling is compared with the same one of the others.
REPEATED_SCREEN = "Início"
SCROLLS_PER_OPENING = 6
# Which of the openings counts, from the least late: the second.
COUNTED_OPENING = 2
# Fewer complete openings than this, and the one that counts could be the one the machine spoiled.
MIN_OPENINGS = 3
SAMPLES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "performance-samples")
FAIL_FACTOR = 2
# The end of the names of the moments measured without sessions.
EMPTY = " (sem dados)"
# In the name of a part of a moment, measured apart and shown without a limit.
PART_MARK = " · "


def messages(path):
    """The process and the text of every entry of the log, skipping lines that are not entries."""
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
                yield entry.get("processID"), message


def read(path):
    """The moments {name: [milliseconds]} and the scrollings {screen: [(process, late, duration)]}."""
    moments, scrolls = {}, {}
    for process, message in messages(path):
        fields = message.split("|")
        try:
            if fields[0] == "Medição" and len(fields) == 3:
                moments.setdefault(fields[1], []).append(float(fields[2]))
            elif fields[0] == "Rolagem" and len(fields) == 4:
                scrolls.setdefault(fields[1], []).append((process, float(fields[2]), float(fields[3])))
        except ValueError:
            continue
    return moments, scrolls


def number(value):
    return f"{value:,.1f}".replace(",", " ").replace(".", ",").replace(" ", ".")


def status(added, limit):
    if added <= limit:
        return "dentro do limite"
    if added <= limit * FAIL_FACTOR:
        return "acima do limite (aviso)"
    return f"acima de {FAIL_FACTOR}× o limite (falha)"


def signed(value, unit):
    return f"{'+' if value >= 0 else '−'}{number(abs(value))} {unit}"


def openings(entries):
    """The scrollings of each opening of the app (one process), in order: [[(late, duration)]]."""
    by_process = {}
    for process, late, duration in entries:
        by_process.setdefault(process, []).append((late, duration))
    return list(by_process.values())


def typical_scrollings(entries):
    """Each of the SCROLLS_PER_OPENING scrollings of the screen, in order, as in the second least late of the
    complete openings: [(late, duration)]. Empty with fewer than MIN_OPENINGS of them."""
    complete = [opening for opening in openings(entries) if len(opening) == SCROLLS_PER_OPENING]
    if len(complete) < MIN_OPENINGS:
        return []
    return [
        sorted(same, key=lambda scrolling: scrolling[0] / scrolling[1] if scrolling[1] > 0 else 0)[COUNTED_OPENING - 1]
        for same in zip(*complete)
    ]


def late_per_second(screen, entries):
    """The frames late of a screen, in milliseconds per second scrolled; None without enough scrollings."""
    if screen == REPEATED_SCREEN:
        scrollings = typical_scrollings(entries)
    else:
        scrollings = [(late, duration) for _, late, duration in entries]
    duration = sum(milliseconds for _, milliseconds in scrollings)
    return sum(late for late, _ in scrollings) / (duration / 1000) if duration > 0 else None


def scroll_report(scrolls):
    """The rows of the scrolling, its problems, and the measures of the Início one by one."""
    problems, rows = [], []
    for screen in SCROLL_SCREENS:
        entries, empty_entries = scrolls.get(screen, []), scrolls.get(screen + EMPTY, [])
        ratio, empty = late_per_second(screen, entries), late_per_second(screen, empty_entries)
        count = f"{len(entries)} + {len(empty_entries)}"
        empty_text = f"{number(empty)} ms/s" if empty is not None else "—"
        # The Início scrolls without sessions too: without that side there is nothing to compare it with.
        if ratio is None or (screen == REPEATED_SCREEN and empty is None):
            problems.append(
                f"Rolagem do {screen}: "
                + ("nenhuma medida no log." if not entries else f"menos de {MIN_OPENINGS} aberturas com as {SCROLLS_PER_OPENING} rolagens.")
            )
            rows.append(f"| {screen} | {count} | — | {empty_text} | — | {SCROLL_LIMIT} ms/s | não medido (falha) |")
            continue
        # Without sessions a screen may be too short to scroll: then all of it counts as added.
        added = ratio - (empty or 0)
        if added > SCROLL_LIMIT * FAIL_FACTOR:
            problems.append(f"Rolagem do {screen}: os 3 anos acrescentam {number(added)} ms atrasados por segundo, acima de {FAIL_FACTOR}× o limite de {SCROLL_LIMIT}.")
        rows.append(
            f"| {screen} | {count} | {number(ratio)} ms/s | {empty_text} | {signed(added, 'ms/s')} | {SCROLL_LIMIT} ms/s | {status(added, SCROLL_LIMIT)} |"
        )
    return rows, problems, measures_of_the_repeated_screen(scrolls)


def measures_of_the_repeated_screen(scrolls):
    """A table with every scrolling of the Início: a line for each opening, and the ones that count."""
    def cell(scrolling):
        return f"{number(scrolling[0])} / {number(scrolling[1])}"

    sides = [("Com 3 anos", REPEATED_SCREEN), ("Sem dados", REPEATED_SCREEN + EMPTY)]
    width = max((len(opening) for _, name in sides for opening in openings(scrolls.get(name, []))), default=0)
    if width == 0:
        return []
    lines = [
        f"Cada rolagem do {REPEATED_SCREEN}, em ms atrasados / ms rolados; de cada uma vale a 2ª menos atrasada das aberturas:",
        "",
        "| Abertura | " + " | ".join(f"{position}ª" for position in range(1, width + 1)) + " |",
        "|---|" + "---|" * width,
    ]
    for side, name in sides:
        entries = scrolls.get(name, [])
        rows = [
            (f"{side}, {index}ª" + ("" if len(opening) == SCROLLS_PER_OPENING else " (incompleta, não conta)"), opening)
            for index, opening in enumerate(openings(entries), 1)
        ]
        rows.append((f"**{side}, a 2ª menor**", typical_scrollings(entries)))
        for title, scrollings in rows:
            cells = [cell(scrolling) for scrolling in scrollings] + ["—"] * (width - len(scrollings))
            lines.append(f"| {title} | " + " | ".join(cells) + " |")
    return lines + [""]


def report(moments, scrolls, migrations=None):
    problems, rows = [], []
    for moment, limit in LIMITS.items():
        values = moments.get(moment, [])
        empty = moments.get(BASELINES.get(moment, moment) + EMPTY, [])
        empty_median = statistics.median(empty) if empty else None
        empty_text = f"{number(empty_median)} ms" if empty else "—"
        if not values or not empty:
            missing = moment if not values else BASELINES.get(moment, moment) + EMPTY
            problems.append(f"{missing}: nenhuma medida no log.")
            median_text = f"{number(statistics.median(values))} ms" if values else "—"
            slowest_text = f"{number(max(values))} ms" if values else "—"
            rows.append(f"| {moment} | {len(values)} + {len(empty)} | {median_text} | {slowest_text} | {empty_text} | — | {limit} ms | não medido (falha) |")
            continue
        median = statistics.median(values)
        added = median - empty_median
        state = status(added, limit)
        if added > limit * FAIL_FACTOR:
            problems.append(f"{moment}: os 3 anos acrescentam {number(added)} ms à mediana, acima de {FAIL_FACTOR}× o limite de {limit} ms.")
        rows.append(
            f"| {moment} | {len(values)} + {len(empty)} | {number(median)} ms | {number(max(values))} ms | {empty_text} | {signed(added, 'ms')} | {limit} ms | {state} |"
        )
    scroll_rows, scroll_problems, scroll_measures = scroll_report(scrolls)
    problems += scroll_problems

    part_rows = []
    for part in sorted(name for name in moments if PART_MARK in name and not name.endswith(EMPTY)):
        values = moments[part]
        empty = moments.get(part + EMPTY, [])
        empty_text = f"{number(statistics.median(empty))} ms" if empty else "—"
        part_rows.append(
            f"| {part} | {len(values)} + {len(empty)} | {number(statistics.median(values))} ms | {number(max(values))} ms | {empty_text} |"
        )

    lines = [
        "## Desempenho com 3 anos de treino",
        "",
        "624 treinos (4 por semana), 14.560 séries e um peso por semana, num armazenamento em disco, no simulador do iPhone 17, "
        "com o código otimizado (-O) e os ganchos de teste. "
        "A coluna Sem dados é a mesma medida sem nenhum treino, na mesma máquina (as aberturas alternam, 5 de cada): o que o simulador e o build levam sozinhos. "
        f"O limite vale para o que os 3 anos acrescentam (a mediana com eles menos a sem dados); o job falha só acima de {FAIL_FACTOR}× o limite, "
        "porque o simulador do CI é mais lento que um iPhone.",
        "",
        "| Momento | Medidas (com + sem dados) | Mediana | Mais lenta | Sem dados | Os 3 anos acrescentam | Limite | Situação |",
        "|---|---|---|---|---|---|---|---|",
        *rows,
        "",
        *(f"O Sem dados de {moment} é o do {baseline}: sem treino não há o que filtrar." for moment, baseline in BASELINES.items()),
        "",
        "| Rolagem | Rolagens (com + sem dados) | Atraso por segundo | Sem dados | Os 3 anos acrescentam | Limite | Situação |",
        "|---|---|---|---|---|---|---|",
        *scroll_rows,
        "",
        *scroll_measures,
    ]
    if part_rows:
        lines += [
            "As partes medidas à parte (cada leitura, sem limite: só mostradas):",
            "",
            "| Parte | Medidas (com + sem dados) | Mediana | Mais lenta | Sem dados |",
            "|---|---|---|---|---|",
            *part_rows,
            "",
        ]
    if migrations is not None:
        if migrations:
            for what, values in migrations.items():
                lines.append(f"**{what}:** {' e '.join(number(value) + ' ms' for value in values)} (sem limite: só mostrada).")
        else:
            problems.append("Migração: nenhuma medida no log do teste.")
            lines.append("**Migração:** não medida.")
        lines.append("")
    if problems:
        lines += ["**Problemas:**", "", *(f"- {problem}" for problem in problems), ""]
    else:
        lines.append(f"O que os 3 anos acrescentam fica até {FAIL_FACTOR}× o limite em todos os momentos e rolagens.")
        lines.append("")
    return "\n".join(lines), problems


def read_migrations(path):
    """The measures "Medição|<what>|<milliseconds>" the migration test printed, by what was measured."""
    migrations = {}
    with open(path, errors="replace") as f:
        for line in f:
            start = line.find("Medição|")
            if start < 0:
                continue
            fields = line[start:].strip().split("|")
            if len(fields) != 3:
                continue
            try:
                migrations.setdefault(fields[1], []).append(float(fields[2]))
            except ValueError:
                continue
    return migrations


def check_samples():
    """The logs of ci/performance-samples still pass or fail as their names say; returns the problems."""
    names = sorted(name for name in os.listdir(SAMPLES_DIR) if name.endswith(".ndjson"))
    problems = []
    for start in ("passa", "falha"):
        if not any(name.startswith(start) for name in names):
            problems.append(f"Nenhum log de exemplo com o nome começando em {start}.")
    for name in names:
        rows, found, measures = scroll_report(read(os.path.join(SAMPLES_DIR, name))[1])
        print(f"{name}: {'falha' if found else 'passa'}")
        print("\n".join(rows + [""] + measures))
        if bool(found) != name.startswith("falha"):
            problems.append(f"{name}: a conferência da rolagem devia dizer {name.split('-')[0]}, e disse {'falha' if found else 'passa'}.")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("log", nargs="?", help="the simulator's log, from log show --style ndjson")
    parser.add_argument("--output", help="where to write the numbers as JSON")
    parser.add_argument("--migration-log", help="the log of the test that migrates a version 8 store with 3 years")
    parser.add_argument("--check-samples", action="store_true", help="only check the logs of ci/performance-samples")
    args = parser.parse_args()
    if args.check_samples:
        problems = check_samples()
        for problem in problems:
            print(f"::error::{problem}")
        sys.exit(1 if problems else 0)
    if not args.log or not args.output:
        parser.error("the log and --output are required")
    try:
        moments, scrolls = read(args.log)
        migrations = read_migrations(args.migration_log) if args.migration_log else None
    except OSError as error:
        print(f"::error::A log could not be read: {error.filename}: {error.strerror}")
        sys.exit(1)
    text, problems = report(moments, scrolls, migrations)
    with open(args.output, "w") as f:
        json.dump({"moments": moments, "scrolls": scrolls, "migrations": migrations, "problems": problems}, f, indent=2, ensure_ascii=False)
    print(text)
    # The lines of the scrolling as they were read, to keep one as a sample when it is needed.
    print("::group::Linhas da rolagem no log")
    for process, message in messages(args.log):
        if message.startswith("Rolagem|"):
            print(json.dumps({"processID": process, "eventMessage": message}, ensure_ascii=False))
    print("::endgroup::")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write(text + "\n")
    for problem in problems:
        print(f"::error::{problem}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
