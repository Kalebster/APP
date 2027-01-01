#!/usr/bin/env python3
"""The screenshots of the CI: their names, the list of the screens that changed since main, and the folders of
the ci-screenshots branch, which holds only images:

  main/                 the screenshots of the last main, what every comparison starts from;
  <branch>/             the screenshots of the last green run of a branch that still exists;
  main|<branch>/comparacao/
                        the screens that changed in that run since the main of then, each in three parts:
                        before, now and the reference of the prototype.

  names FOLDER          prints the names of the screens of a folder of exported screenshots;
  title INFO            prints which main the comparison starts from ("main 95ef42c, iOS 26.5");
  summary COMPARISON    adds the list of a job's comparison to the run summary;
  publish               puts the screenshots and the comparisons of a run in a copy of the branch, and prints
                        what goes to the run summary;
  promote               makes those of a branch the ones of main, after a merge whose files the branch already
                        tested (ci/same_files.py).

The comparison itself is ci/compare_screenshots.swift. Only the standard library is used.
"""

import argparse
import json
import os
import re
import shutil
import sys

INFO = "info.json"
COMPARISON = "comparison.json"
COMPARISON_FOLDER = "comparacao"
SIZES_SUFFIX = "-tamanhos"
SECTIONS = [
    ("mudou", "Telas que mudaram"),
    ("nova", "Telas novas (não existem no main)"),
    ("rolagem", "Telas que rolam até um lugar um pouco diferente a cada rodada (olhar à mão)"),
]


def screen_name(file):
    """"22-home" from "22-home_0_<id>.png"."""
    return re.sub(r"_\d+_[0-9A-Fa-f-]{36}", "", file.removesuffix(".png"))


def order(name):
    return [int(part) if part.isdigit() else part for part in re.split(r"(\d+)", name)]


def screens_of(folder):
    """{name: file} of the app's screens in a folder: their names start with a number."""
    found = {}
    for file in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        name = screen_name(file)
        if not file.endswith(".png") or not re.match(r"^\d+-", name):
            continue
        if name in found:
            raise SystemExit(f"::error::The screenshot {name} came twice, in {found[name]} and {file}.")
        found[name] = os.path.join(folder, file)
    return found


def read_json(path, fallback):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return fallback


def title_of(info):
    return f"main {info['commit'][:7]}, iOS {info['ios']}" if info else "main"


def lists(screens, link=None):
    """The lines that list the screens of a comparison, by what happened to them; `link` writes the name."""
    lines = [f"{len(screens)} telas comparadas: " + ", ".join(
        f"{sum(screen['state'] == state for screen in screens)} {text}"
        for state, text in (("igual", "iguais"), ("mudou", "mudaram"), ("nova", "novas"), ("rolagem", "com rolagem que varia"))
    ) + ".", ""]
    for state, title in SECTIONS:
        chosen = [screen for screen in screens if screen["state"] == state]
        if not chosen:
            continue
        lines += [f"### {title}: {len(chosen)}", ""]
        for screen in chosen:
            areas = "; ".join(screen["areas"][:6]) + (f"; mais {len(screen['areas']) - 6}" if len(screen["areas"]) > 6 else "")
            reference = "" if screen["hasReference"] else " (sem referência no protótipo)"
            lines.append(f"- {link(screen['name']) if link else '`' + screen['name'] + '`'}{': ' + areas if areas else ''}{reference}")
        lines.append("")
    return lines


def summary(arguments):
    screens = read_json(arguments.comparison, None)
    if screens is None:
        print("No comparison to show.")
        return
    text = "\n".join([f"## Telas que mudaram desde o {arguments.title}", ""] + lists(screens))
    print(text)
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text + "\n")


def folder_of(branch):
    return re.sub(r"[^A-Za-z0-9._-]", "-", branch)


def write(path, lines):
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")


def about(info):
    tested = info.get("tested")
    return [
        f"- Branch: `{info['branch']}`",
        f"- Commit: `{info['commit']}`",
        f"- Xcode {info['xcode']}, iOS {info['ios']}",
        f"- Execução: {info['run']}",
        f"- Data (UTC): {info['date']}",
        *([f"- Fotos da rodada do commit `{tested['commit'][:7]}` da branch `{tested['branch']}`, que tem os mesmos arquivos"] if tested else []),
        "",
    ]


def publish(arguments):
    root = arguments.branch_copy
    new, comparison, images = {}, [], {}
    for part in sorted(os.listdir(arguments.screenshots)):
        found = screens_of(os.path.join(arguments.screenshots, part))
        print(f"{part}: {len(found)} screenshots", file=sys.stderr)
        repeated = sorted(set(found) & set(new))
        if repeated:
            raise SystemExit(f"::error::Screenshots that came from more than one job: {', '.join(repeated)}.")
        new.update(found)
    if not new:
        raise SystemExit("::error::No screenshots found to publish.")
    for part in sorted(os.listdir(arguments.comparisons)) if os.path.isdir(arguments.comparisons) else []:
        folder = os.path.join(arguments.comparisons, part)
        screens = read_json(os.path.join(folder, COMPARISON), [])
        comparison += screens
        images.update({screen["name"]: os.path.join(folder, f"{screen['name']}.jpg") for screen in screens if screen["state"] != "igual"})
    comparison.sort(key=lambda screen: order(screen["name"]))
    main_info = read_json(os.path.join(root, "main", INFO), None)
    # The run of the other sizes never has the screens of main.
    sizes = arguments.branch.endswith(SIZES_SUFFIX)
    gone = [] if sizes else sorted(set(screens_of(os.path.join(root, "main"))) - set(new), key=order)

    # The folders of the branches that no longer exist go away; main always stays.
    with open(arguments.branches) as f:
        kept = {"main"} | {folder_of(line.strip()) for line in f if line.strip()}
    # Each branch has a second folder, with the run of the other sizes of iPhone.
    kept |= {f"{name}{SIZES_SUFFIX}" for name in kept}
    for name in os.listdir(root):
        path = os.path.join(root, name)
        if name != ".git" and (not os.path.isdir(path) or name not in kept):
            shutil.rmtree(path) if os.path.isdir(path) else os.remove(path)

    info = {
        "branch": arguments.branch, "commit": arguments.commit, "run": arguments.run, "date": arguments.date,
        "xcode": arguments.xcode, "ios": arguments.ios, "screens": len(new),
        "changed": sum(screen["state"] == "mudou" for screen in comparison),
    }
    name = folder_of(arguments.branch)
    folder = os.path.join(root, name)
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(os.path.join(folder, COMPARISON_FOLDER))
    for screen, file in new.items():
        shutil.copyfile(file, os.path.join(folder, f"{screen}.png"))
    with open(os.path.join(folder, INFO), "w") as f:
        json.dump(info, f, indent=2, ensure_ascii=False)
    lines = [f"# Screenshots de {arguments.branch}", "", *about(info), f"[As telas que mudaram desde o main]({COMPARISON_FOLDER}/README.md)", ""]
    for screen in sorted(new, key=order):
        lines += [f"## {screen}", "", f"![{screen}]({screen}.png)", ""]
    write(os.path.join(folder, "README.md"), lines)

    title = title_of(main_info)
    lines = [f"# {arguments.branch}: as telas que mudaram desde o {title}", "", *about(info)]
    lines += ["Em cada imagem: antes, agora e a referência do protótipo. O risco rosa mostra as linhas que mudaram.", ""]
    lines += lists(comparison, link=lambda screen: f"[{screen}](#{screen})")
    if gone:
        lines += [f"### Telas do main que esta rodada não tem: {len(gone)}", "", *(f"- `{screen}`" for screen in gone), ""]
    for screen in comparison:
        image = images.get(screen["name"])
        if image and os.path.exists(image):
            shutil.copyfile(image, os.path.join(folder, COMPARISON_FOLDER, f"{screen['name']}.jpg"))
            lines += [f"## {screen['name']}", "", f"![{screen['name']}]({screen['name']}.jpg)", ""]
    write(os.path.join(folder, COMPARISON_FOLDER, "README.md"), lines)

    write_index(root)

    text = [f"## Telas que mudaram desde o {title}", ""] + lists(comparison)
    if gone:
        text += [f"Telas do main que esta rodada não tem: {', '.join(gone)}.", ""]
    print("\n".join(text))


def write_index(root):
    """The list of the folders, at the root of the branch."""
    lines = ["# Screenshots do CI", "", "Só imagens. Cada pasta tem os screenshots da última rodada verde da branch e, em `comparacao`, as telas que mudaram desde o main.", ""]
    lines += ["| Pasta | Commit | iOS | Telas | Mudaram | Data (UTC) | Execução |", "|---|---|---|---|---|---|---|"]
    for name in sorted((entry for entry in os.listdir(root) if os.path.exists(os.path.join(root, entry, INFO))), key=lambda entry: (entry != "main", entry)):
        info = read_json(os.path.join(root, name, INFO), {})
        lines.append(
            f"| [{name}]({name}/README.md) | `{info['commit'][:7]}` | {info['ios']} | {info['screens']} | "
            f"[{info['changed']}]({name}/{COMPARISON_FOLDER}/README.md) | {info['date']} | {info['run']} |"
        )
    write(os.path.join(root, "README.md"), lines)


def promote(arguments):
    """The folder of `branch` becomes main's, with the commit of main in its pages. It must be the one of `tested`, the
    commit of the branch that has the files of main."""
    root = arguments.branch_copy
    source, target = (os.path.join(root, folder_of(name)) for name in (arguments.branch, "main"))
    old = read_json(os.path.join(source, INFO), None)
    if not old or old["branch"] != arguments.branch or old["commit"] != arguments.tested:
        raise SystemExit(f"::error::The folder of {arguments.branch} does not hold the screenshots of {arguments.tested[:7]}.")
    found = screens_of(source)
    if len(found) != old["screens"]:
        raise SystemExit(f"::error::The folder of {arguments.branch} has {len(found)} screenshots, not the {old['screens']} published.")
    info = {**old, "branch": "main", "commit": arguments.commit, "date": arguments.date, "tested": {"branch": old["branch"], "commit": old["commit"]}}
    shutil.rmtree(target, ignore_errors=True)
    shutil.copytree(source, target)
    with open(os.path.join(target, INFO), "w") as f:
        json.dump(info, f, indent=2, ensure_ascii=False)
    for page, title in (("README.md", "# Screenshots de "), (os.path.join(COMPARISON_FOLDER, "README.md"), "# ")):
        path = os.path.join(target, page)
        with open(path) as f:
            text = f.read()
        text = text.replace("\n".join(about(old)), "\n".join(about(info)), 1).replace(title + old["branch"], title + "main", 1)
        with open(path, "w") as f:
            f.write(text)
    write_index(root)
    print(f"{len(found)} telas do commit {old['commit'][:7]} de {old['branch']} passaram a ser as do main ({arguments.commit[:7]}).")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    command = commands.add_parser("names")
    command.add_argument("folder")
    command = commands.add_parser("title")
    command.add_argument("info")
    command = commands.add_parser("summary")
    command.add_argument("comparison")
    command.add_argument("--title", required=True)
    command = commands.add_parser("publish")
    for name in ("screenshots", "comparisons", "branch-copy", "branches", "branch", "commit", "run", "date", "xcode", "ios"):
        command.add_argument(f"--{name}", required=True)
    command = commands.add_parser("promote")
    for name in ("branch-copy", "branch", "tested", "commit", "date"):
        command.add_argument(f"--{name}", required=True)
    arguments = parser.parse_args()
    if arguments.command == "names":
        print("\n".join(sorted(screens_of(arguments.folder), key=order)))
    elif arguments.command == "title":
        print(title_of(read_json(arguments.info, None)))
    elif arguments.command == "summary":
        summary(arguments)
    elif arguments.command == "promote":
        promote(arguments)
    else:
        publish(arguments)


if __name__ == "__main__":
    main()
