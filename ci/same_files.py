#!/usr/bin/env python3
"""After a merge: whether the full CI of the pull request already tested exactly the files main has now, so the tests
need not run again and its screenshots become those of main.

Every condition must hold; with any difference, doubt or failure, main runs everything:

  1. the commit of main came from one merged pull request, of a branch of this repository;
  2. a commit of that pull request has the same tree of files (the same hash of git, so no file differs);
  3. that commit has a full run of the iOS CI, started by its push: finished, green, with the 11 jobs of JOBS green
     and none besides them (the short diagnostic run and the run of the sizes have others, so they never count);
  4. the screenshots published for that branch are those of that commit.

What was found goes to the run summary and to the outputs of the step: `commit`, `branch` and `run`, all empty when
main runs everything. It reads the GitHub API with `gh`; the tests are in ci/test_same_files.py. Only the standard
library is used.
"""

import json
import os
import re
import subprocess
import sys
import urllib.parse

WORKFLOW = ".github/workflows/ios-ci.yml"
# The jobs of a full run, by name. A job renamed or added there, and not here, makes main run everything.
JOBS = {
    "UI tests 1/4 (iPhone 17)",
    "UI tests 2/4 (iPhone 17)",
    "UI tests 3/4 (iPhone 17)",
    "UI tests 4/4 (iPhone 17)",
    "UI tests 375x667 (iPhone SE (3rd generation))",
    "UI tests 440x956 (iPhone 17 Pro Max)",
    "Desempenho com 3 anos (iPhone 17)",
    "Unit tests and Release",
    "iOS 26.5, com o app do Xcode 27 (iPhone 17)",
    "Interface tests complete",
    "Publish screenshots to ci-screenshots branch",
}
# The two that only work on main, skipped in the run of a branch.
ONLY_ON_MAIN = {"Os arquivos do main já passaram no PR?", "Fotos do PR como as do main"}
BRANCH = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._/-]*$")
SHA = re.compile(r"^[0-9a-f]{40}$")


class Different(Exception):
    """A condition that does not hold; its message says why main runs everything."""


def github(path, **query):
    """The answer of the GitHub API to `path`; `raw` asks for the content of a file."""
    raw = query.pop("raw", False)
    address = path + ("?" + urllib.parse.urlencode(query) if query else "")
    command = ["gh", "api", address]
    if raw:
        command += ["-H", "Accept: application/vnd.github.raw"]
    result = subprocess.run(command, capture_output=True, text=True, timeout=60)
    if result.returncode != 0:
        raise RuntimeError(f"{address}: {result.stderr.strip()[:300]}")
    return json.loads(result.stdout)


def pages(get, path, key=None, **query):
    """Every item of a list of the API, 100 at a time."""
    items = []
    for page in range(1, 11):
        answer = get(path, per_page=100, page=page, **query)
        found = answer[key] if key else answer
        items += found
        if len(found) < 100:
            return items
    raise Different(f"a lista {path} é longa demais para conferir")


def same(one, other):
    """Whether two names of repositories are the same: GitHub ignores their case."""
    return (one or "").lower() == (other or "").lower()


def merged_pull(get, repository, commit):
    """The one pull request whose merge is `commit`."""
    found = [
        pull for pull in pages(get, f"repos/{repository}/commits/{commit}/pulls")
        if pull.get("merged_at") and pull.get("merge_commit_sha") == commit and pull["base"]["ref"] == "main"
    ]
    if len(found) != 1:
        raise Different(f"o commit não veio do merge de um PR (achados: {len(found)})")
    pull = found[0]
    if not same((pull["head"].get("repo") or {}).get("full_name"), repository):
        raise Different(f"o PR #{pull['number']} não é de uma branch deste repositório")
    if not BRANCH.match(pull["head"]["ref"]) or ".." in pull["head"]["ref"]:
        raise Different(f"o PR #{pull['number']} tem uma branch com um nome que a conferência não aceita")
    return pull


def full_green_run(get, repository, commit, branch):
    """The number of the full and green run of the push of `commit`; `None` without one."""
    runs = pages(get, f"repos/{repository}/actions/runs", key="workflow_runs", head_sha=commit, event="push", status="success")
    for run in runs:
        if not (
            run["path"].split("@")[0] == WORKFLOW and run["event"] == "push" and run["head_sha"] == commit
            and run["head_branch"] == branch and run["status"] == "completed" and run["conclusion"] == "success"
            and same(run["repository"]["full_name"], repository) and same((run.get("head_repository") or {}).get("full_name"), repository)
        ):
            continue
        jobs = pages(get, f"repos/{repository}/actions/runs/{run['id']}/jobs", key="jobs", filter="latest")
        tested = [job for job in jobs if job["name"] not in ONLY_ON_MAIN]
        if sorted(job["name"] for job in tested) == sorted(JOBS) and all(job["conclusion"] == "success" for job in tested):
            return run["id"]
    return None


def check(get, repository, commit, folder_of):
    """The commit of the pull request that already tested the files of `commit`: {pull, branch, commit, run}."""
    if not SHA.match(commit):
        raise Different("o commit do main não foi reconhecido")
    tree = get(f"repos/{repository}/git/commits/{commit}")["tree"]["sha"]
    pull = merged_pull(get, repository, commit)
    number, branch = pull["number"], pull["head"]["ref"]
    equal = [item["sha"] for item in pages(get, f"repos/{repository}/pulls/{number}/commits") if item["commit"]["tree"]["sha"] == tree]
    if not equal:
        raise Different(f"nenhum commit do PR #{number} tem os mesmos arquivos do main")
    for candidate in reversed(equal):
        run = full_green_run(get, repository, candidate, branch)
        if run is None:
            continue
        try:
            published = get(f"repos/{repository}/contents/{urllib.parse.quote(folder_of(branch))}/info.json", ref="ci-screenshots", raw=True)
        except RuntimeError as problem:
            raise Different(f"as fotos da branch {branch} não foram encontradas em ci-screenshots ({problem})")
        if published.get("commit") != candidate or published.get("branch") != branch:
            raise Different(f"as fotos publicadas da branch {branch} não são as do commit {candidate[:7]}")
        return {"pull": number, "branch": branch, "commit": candidate, "run": run}
    raise Different(f"o commit do PR #{number} com os mesmos arquivos do main ({equal[-1][:7]}) não tem o CI completo verde")


def main():
    # Only to name the folder of a branch as the publication does.
    from screenshots import folder_of

    repository, commit = os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_SHA"]
    found = {"commit": "", "branch": "", "run": ""}
    try:
        found = check(github, repository, commit, folder_of)
        address = f"{os.environ.get('GITHUB_SERVER_URL', 'https://github.com')}/{repository}/actions/runs/{found['run']}"
        text = [
            "## Os testes não rodaram de novo",
            "",
            f"O main (`{commit[:7]}`) tem exatamente os mesmos arquivos do commit `{found['commit'][:7]}` do PR #{found['pull']}, "
            f"que passou no CI completo, com os {len(JOBS)} jobs verdes: {address}",
            "",
            "As fotos daquela rodada passam a ser as do main.",
        ]
    except Different as reason:
        text = ["## O CI completo rodou", "", f"Motivo: {reason}."]
    except Exception as problem:  # An answer missing, late or in another form: the doubt runs everything.
        text = ["## O CI completo rodou", "", f"Motivo: a conferência com o PR falhou ({type(problem).__name__}: {str(problem)[:300]})."]
    print("\n".join(text))
    for variable, lines in (("GITHUB_STEP_SUMMARY", text), ("GITHUB_OUTPUT", [f"{key}={found[key]}" for key in ("commit", "branch", "run")])):
        if os.environ.get(variable):
            with open(os.environ[variable], "a") as f:
                f.write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
