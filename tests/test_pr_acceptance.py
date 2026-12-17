"""Exercise the maintainer workflow without GitHub credentials or firmware."""

import io
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import pr_acceptance as pr

SHA = "a" * 40
OPEN = {"state": "open", "head": {"sha": SHA}}


class TestPRAcceptance(unittest.TestCase):
    def setUp(self):
        self.api = self.enterContext(patch.object(pr, "api", return_value=OPEN))
        self.enterContext(
            patch.dict(os.environ, GITHUB_RUN_ID="42", GITHUB_ACTOR="maintainer")
        )
        self.enterContext(patch("sys.stdout", new_callable=io.StringIO))

    def test_dispatch_pins_one_head_on_main(self):
        with patch("sys.stdin", io.StringIO("y\n")), patch("subprocess.run") as run:
            pr.dispatch("172")
        self.api.assert_called_once_with("pulls/172")
        run.assert_called_once_with(
            [
                "gh",
                "workflow",
                "run",
                "test-pr.yml",
                "--repo",
                "github.com/rwjblue/ft-891-patches",
                "--ref",
                "main",
                "-f",
                "pr=172",
                "-f",
                f"sha={SHA}",
            ],
            check=True,
        )

    def test_no_implicit_authorization(self):
        for answer in ("", "\n", "n\n"):
            with (
                patch("sys.stdin", io.StringIO(answer)),
                patch("subprocess.run") as run,
            ):
                with self.assertRaisesRegex(SystemExit, "Not dispatched"):
                    pr.dispatch("172")
                run.assert_not_called()

    def test_invalid_numbers_never_reach_github(self):
        for number in ("", "0", "-1", "1/commits", "1\n"):
            with self.assertRaises(SystemExit):
                pr.start(number, SHA)
        self.api.assert_not_called()

    def test_stale_or_closed_pr_stops_before_comment(self):
        for pull in (OPEN, dict(OPEN, state="closed")):
            self.api.return_value = pull
            with self.assertRaises(SystemExit):
                pr.start("172", "b" * 40 if pull == OPEN else SHA)
            self.api.assert_called_once_with("pulls/172")
            self.api.reset_mock()

    def test_report_updates_only_this_runs_comment_and_flags_new_head(self):
        self.api.side_effect = [OPEN, {"id": 123}, {"head": {"sha": "b" * 40}}, {}]
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "output"
            with patch.dict(os.environ, GITHUB_OUTPUT=str(output)):
                pr.start("172", SHA)
            self.assertEqual(output.read_text(), "comment_id=123\n")
        with patch.dict(os.environ, COMMENT_ID="123", RESULT="success"):
            pr.finish("172", SHA)
        post = self.api.call_args_list[1].args
        update = self.api.call_args_list[3].args
        self.assertEqual(post[0], "issues/172/comments")
        self.assertIn("Running", post[-1])
        self.assertEqual(update[:-1], ("issues/comments/123", "-X", "PATCH", "-f"))
        for text in ("Passed", "head changed", SHA, "@maintainer", "/actions/runs/42"):
            self.assertIn(text, update[-1])

    def test_non_success_never_reports_passed(self):
        for result in ("failure", "cancelled", "skipped", ""):
            with patch.dict(os.environ, COMMENT_ID="123", RESULT=result):
                pr.finish("172", SHA)
            body = self.api.call_args.args[-1]
            self.assertNotIn("Passed", body)
            self.assertNotIn("head changed", body)
