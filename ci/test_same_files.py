#!/usr/bin/env python3
"""Tests of the check of main after a merge (ci/same_files.py) and of its screenshots (ci/screenshots.py promote),
with answers of the GitHub API written here: only the exact case skips the tests. Run by the CI (ui-tests-complete):
python3 ci/test_same_files.py. Only the standard library is used."""

import copy
import json
import os
import subprocess
import sys
import tempfile
import unittest

import same_files
from screenshots import folder_of

REPOSITORY = "dono/app"
MAIN, GREEN, OLD = "a" * 40, "b" * 40, "c" * 40
BRANCH = "etapa-1"


def answers():
    """The exact case: a pull request of 2 commits, whose last one has the files of main and a full green run."""
    repository = {"full_name": "Dono/App"}
    return {
        f"repos/{REPOSITORY}/git/commits/{MAIN}": {"tree": {"sha": "t2"}},
        f"repos/{REPOSITORY}/commits/{MAIN}/pulls": [{
            "number": 7, "merged_at": "2026-12-31T04:34:46Z", "merge_commit_sha": MAIN,
            "base": {"ref": "main"}, "head": {"ref": BRANCH, "repo": repository},
        }],
        f"repos/{REPOSITORY}/pulls/7/commits": [
            {"sha": OLD, "commit": {"tree": {"sha": "t1"}}},
            {"sha": GREEN, "commit": {"tree": {"sha": "t2"}}},
        ],
        f"repos/{REPOSITORY}/actions/runs": {"workflow_runs": [{
            "id": 99, "path": same_files.WORKFLOW, "event": "push", "head_sha": GREEN, "head_branch": BRANCH,
            "status": "completed", "conclusion": "success", "repository": repository, "head_repository": repository,
        }]},
        f"repos/{REPOSITORY}/actions/runs/99/jobs": {"jobs": (
            [{"name": name, "conclusion": "success"} for name in sorted(same_files.JOBS)]
            + [{"name": name, "conclusion": "skipped"} for name in sorted(same_files.ONLY_ON_MAIN)]
        )},
        f"repos/{REPOSITORY}/contents/{BRANCH}/info.json": {"commit": GREEN, "branch": BRANCH},
    }


class SameFiles(unittest.TestCase):
    def check(self, change=lambda api: None):
        api = answers()
        change(api)

        def get(path, **query):
            if path not in api:
                raise RuntimeError(f"{path}: Not Found")
            return copy.deepcopy(api[path])

        return same_files.check(get, REPOSITORY, MAIN, folder_of)

    def refuses(self, reason, change):
        with self.assertRaises(same_files.Different) as raised:
            self.check(change)
        self.assertIn(reason, str(raised.exception))

    def test_the_exact_case_skips(self):
        self.assertEqual(self.check(), {"pull": 7, "branch": BRANCH, "commit": GREEN, "run": 99})

    def test_no_pull_request_or_another_one_runs_everything(self):
        pulls = f"repos/{REPOSITORY}/commits/{MAIN}/pulls"
        self.refuses("não veio do merge", lambda api: api.update({pulls: []}))
        self.refuses("não veio do merge", lambda api: api[pulls][0].update(merged_at=None))
        self.refuses("não veio do merge", lambda api: api[pulls][0].update(merge_commit_sha=OLD))
        self.refuses("não veio do merge", lambda api: api[pulls][0]["base"].update(ref="outra"))
        self.refuses("não veio do merge", lambda api: api[pulls].append(api[pulls][0]))

    def test_a_branch_of_another_repository_runs_everything(self):
        pulls = f"repos/{REPOSITORY}/commits/{MAIN}/pulls"
        self.refuses("não é de uma branch deste", lambda api: api[pulls][0]["head"].update(repo={"full_name": "outro/app"}))
        self.refuses("não é de uma branch deste", lambda api: api[pulls][0]["head"].update(repo=None))
        self.refuses("nome que a conferência não aceita", lambda api: api[pulls][0]["head"].update(ref="a/../main"))
        self.refuses("nome que a conferência não aceita", lambda api: api[pulls][0]["head"].update(ref="x$(id)"))

    def test_other_files_run_everything(self):
        self.refuses("mesmos arquivos", lambda api: api[f"repos/{REPOSITORY}/git/commits/{MAIN}"]["tree"].update(sha="t3"))
        # The files of an earlier commit, whose own run was not full and green.
        self.refuses("não tem o CI completo verde", lambda api: api[f"repos/{REPOSITORY}/git/commits/{MAIN}"]["tree"].update(sha="t1"))

    def test_a_run_that_is_not_the_full_green_one_runs_everything(self):
        runs, jobs = f"repos/{REPOSITORY}/actions/runs", f"repos/{REPOSITORY}/actions/runs/99/jobs"
        for change in (
            {"conclusion": "failure"}, {"conclusion": "cancelled"}, {"status": "in_progress", "conclusion": None},
            {"event": "workflow_dispatch"}, {"head_sha": OLD}, {"head_branch": "outra"}, {"path": ".github/workflows/prova.yml"},
            {"head_repository": {"full_name": "outro/app"}}, {"head_repository": None},
        ):
            with self.subTest(change):
                self.refuses("não tem o CI completo verde", lambda api: api[runs]["workflow_runs"][0].update(change))
        self.refuses("não tem o CI completo verde", lambda api: api[runs].update(workflow_runs=[]))
        for name in sorted(same_files.JOBS):
            for conclusion in ("failure", "cancelled", "skipped", None):
                with self.subTest(name=name, conclusion=conclusion):
                    self.refuses("não tem o CI completo verde", lambda api: [
                        job.update(conclusion=conclusion) for job in api[jobs]["jobs"] if job["name"] == name
                    ])
            with self.subTest(missing=name):
                self.refuses("não tem o CI completo verde", lambda api: api[jobs].update(
                    jobs=[job for job in api[jobs]["jobs"] if job["name"] != name]
                ))
        # The short run and that of the sizes: other jobs.
        self.refuses("não tem o CI completo verde", lambda api: api[jobs]["jobs"].append(
            {"name": "Diagnóstico — rodada curta (não vale como CI da etapa)", "conclusion": "success"}
        ))

    def test_other_screenshots_run_everything(self):
        info = f"repos/{REPOSITORY}/contents/{BRANCH}/info.json"
        self.refuses("não são as do commit", lambda api: api[info].update(commit=OLD))
        self.refuses("não foram encontradas", lambda api: api.pop(info))

    def test_the_names_of_the_jobs_are_those_of_the_workflow(self):
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", same_files.WORKFLOW)) as f:
            workflow = f.read()
        self.assertEqual(len(same_files.JOBS), 11)
        for text in (
            "format('UI tests {0}/4 (iPhone 17)', matrix.part)", '\'["1", "2", "3", "4"]\'',
            '{"size": "375x667", "device": "iPhone SE (3rd generation)"}', '{"size": "440x956", "device": "iPhone 17 Pro Max"}',
            "format('UI tests {0} ({1})', matrix.size, matrix.device)",
            *(name for name in same_files.JOBS | same_files.ONLY_ON_MAIN if not name.startswith("UI tests")),
        ):
            self.assertIn(text, workflow)

    def test_an_answer_that_fails_runs_everything(self):
        # `gh` cannot answer: the outputs stay empty, and the step does not fail.
        with tempfile.TemporaryDirectory() as folder:
            gh = os.path.join(folder, "gh")
            with open(gh, "w") as f:
                f.write("#!/bin/sh\nexit 1\n")
            os.chmod(gh, 0o755)
            output, summary = (os.path.join(folder, name) for name in ("output", "summary"))
            result = subprocess.run(
                [sys.executable, same_files.__file__], capture_output=True, text=True,
                env={**os.environ, "PATH": folder + os.pathsep + os.environ["PATH"], "GITHUB_REPOSITORY": REPOSITORY,
                     "GITHUB_SHA": MAIN, "GITHUB_OUTPUT": output, "GITHUB_STEP_SUMMARY": summary},
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            with open(output) as f:
                self.assertEqual(f.read(), "commit=\nbranch=\nrun=\n")
            with open(summary) as f:
                self.assertIn("O CI completo rodou", f.read())


class Promote(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = self.folder.name
        for name, commit, screens in (("main", OLD, ["1-antiga", "2-inicio"]), (BRANCH, GREEN, ["2-inicio", "3-nova"])):
            info = {"branch": name, "commit": commit, "run": f"https://run/{name}", "date": "2026-12-30 10:00", "xcode": "27.3",
                    "ios": "27.2", "screens": len(screens), "changed": 1}
            path = os.path.join(self.root, name)
            os.makedirs(os.path.join(path, "comparacao"))
            from screenshots import about, write
            for screen in screens:
                with open(os.path.join(path, f"{screen}.png"), "w") as f:
                    f.write(f"{name} {screen}")
            with open(os.path.join(path, "info.json"), "w") as f:
                json.dump(info, f)
            write(os.path.join(path, "README.md"), [f"# Screenshots de {name}", "", *about(info), "fim"])
            write(os.path.join(path, "comparacao", "README.md"), [f"# {name}: as telas que mudaram desde o main", "", *about(info), "fim"])

    def tearDown(self):
        self.folder.cleanup()

    def promote(self, tested=GREEN):
        script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "screenshots.py")
        return subprocess.run(
            [sys.executable, script, "promote", "--branch-copy", self.root, "--branch", BRANCH, "--tested", tested,
             "--commit", MAIN, "--date", "2026-12-31 12:00"], capture_output=True, text=True,
        )

    def read(self, *path):
        with open(os.path.join(self.root, *path)) as f:
            return f.read()

    def test_the_screens_of_the_branch_become_those_of_main(self):
        result = self.promote()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(sorted(name for name in os.listdir(os.path.join(self.root, "main")) if name.endswith(".png")), ["2-inicio.png", "3-nova.png"])
        self.assertEqual(self.read("main", "2-inicio.png"), f"{BRANCH} 2-inicio")
        info = json.loads(self.read("main", "info.json"))
        self.assertEqual((info["branch"], info["commit"], info["run"], info["screens"]), ("main", MAIN, f"https://run/{BRANCH}", 2))
        self.assertEqual(info["tested"], {"branch": BRANCH, "commit": GREEN})
        for page in (("main", "README.md"), ("main", "comparacao", "README.md")):
            text = self.read(*page)
            self.assertIn(MAIN, text)
            self.assertIn(GREEN[:7], text)
            self.assertTrue(text.startswith(("# Screenshots de main\n", "# main: ")), text[:60])
        self.assertIn(f"| [main](main/README.md) | `{MAIN[:7]}` |", self.read("README.md"))
        # The branch keeps its own.
        self.assertEqual(json.loads(self.read(BRANCH, "info.json"))["commit"], GREEN)

    def test_the_screens_of_another_commit_stay_out(self):
        before = self.read("main", "info.json")
        self.assertNotEqual(self.promote(tested=OLD).returncode, 0)
        os.remove(os.path.join(self.root, BRANCH, "3-nova.png"))
        self.assertNotEqual(self.promote().returncode, 0)
        self.assertEqual(self.read("main", "info.json"), before)
        self.assertTrue(os.path.exists(os.path.join(self.root, "main", "1-antiga.png")))


if __name__ == "__main__":
    unittest.main()
