"""Exercise the privileged retry step offline with captured GitHub response shapes."""
import json
import os
from pathlib import Path
import textwrap
import unittest
from unittest.mock import patch


WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/retry-ci.yml"
STEP = textwrap.dedent(WORKFLOW.read_text().split("        run: |\n", 1)[1])
REPO = "repos/fixture/FileMint"
RUN = f"{REPO}/actions/runs/42"
UNASSIGNED = {"conclusion": "cancelled", "runner_id": 0, "steps": []}
ACQUISITION = "The job was not acquired by Runner of type hosted even after multiple attempts"


class RetryTests(unittest.TestCase):
    def setUp(self):
        self.first = dict(UNASSIGNED, id=1, name="macOS 15", labels=["macos-15"], run_attempt=1)
        self.second = dict(id=2, name="macOS 26", labels=["macos-26"], run_attempt=1,
                           conclusion="success", runner_id=123, steps=[{}])
        self.aggregate = dict(name="Verify core behavior", conclusion="failure", run_attempt=1)
        self.responses = {
            f"{RUN}/jobs": {"total_count": 3, "jobs": [self.first, self.second, self.aggregate]},
            f"{REPO}/check-runs/1/annotations": [{"message": ACQUISITION}],
            f"{REPO}/check-runs/2/annotations": [{"message": ACQUISITION}],
        }

    def check_retry(self, target=None):
        def read(command):
            self.assertEqual(command[:2], ["gh", "api"])
            return json.dumps(self.responses[command[2]])

        with patch.dict(os.environ, GITHUB_REPOSITORY="fixture/FileMint", RUN_ID="42"), \
                patch("subprocess.check_output", side_effect=read), patch("subprocess.run") as post:
            try:
                exec(compile(STEP, str(WORKFLOW), "exec"), {})
            except SystemExit as stop:
                self.assertEqual(stop.code, 0)
            if target:
                post.assert_called_once_with(["gh", "api", "--method", "POST", target], check=True)
            else:
                post.assert_not_called()

    def test_retry_only_unassigned_job(self):
        self.check_retry(f"{REPO}/actions/jobs/1/rerun")

    def test_both_unassigned_need_two_confirmations_and_one_request(self):
        self.second.update(UNASSIGNED)
        self.check_retry(f"{RUN}/rerun")
        self.responses[f"{REPO}/check-runs/2/annotations"] = [{"message": "Cancelled by user"}]
        self.check_retry()

    def test_never_retry_started_cancelled_or_failed_checks(self):
        for job, change in [(self.first, {"runner_id": 123}), (self.first, {"steps": [{}]}),
                            (self.second, {"conclusion": "failure"}), (self.first, {"run_attempt": 2}),
                            (self.aggregate, {"conclusion": "cancelled"})]:
            with self.subTest(change=change), patch.dict(job, change):
                self.check_retry()
        self.responses[f"{REPO}/check-runs/1/annotations"] = []
        self.check_retry()


if __name__ == "__main__":
    unittest.main()
