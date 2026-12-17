"""Dispatch and report a single maintainer-authorized RadioSim run."""

import json
import os
import re
import subprocess
import sys

REPO = "rwjblue/ft-891-patches"


def api(path: str, *args: str) -> dict:
    return json.loads(
        subprocess.check_output(
            ["gh", "api", "--hostname", "github.com", f"repos/{REPO}/{path}", *args],
            text=True,
        )
    )


def open_head(pr: str) -> str:
    if not re.fullmatch(r"[1-9][0-9]*", pr):
        raise SystemExit("Expected a positive PR number.")
    pull = api(f"pulls/{pr}")
    if pull["state"] != "open":
        raise SystemExit(f"PR #{pr} is not open.")
    sha = pull["head"]["sha"]
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise SystemExit("Expected a full head commit SHA.")
    return sha


def dispatch(pr: str) -> None:
    sha = open_head(pr)
    print(f"PR #{pr}: https://github.com/{REPO}/pull/{pr}/commits/{sha}")
    print("Run this revision with private firmware? [y/N] ", end="", flush=True)
    if sys.stdin.readline().strip().lower() not in ("y", "yes"):
        raise SystemExit("Not dispatched.")
    subprocess.run(
        [
            "gh",
            "workflow",
            "run",
            "test-pr.yml",
            "--repo",
            f"github.com/{REPO}",
            "--ref",
            "main",
            "-f",
            f"pr={pr}",
            "-f",
            f"sha={sha}",
        ],
        check=True,
    )


def comment(pr: str, sha: str, status: str) -> str:
    run = f"https://github.com/{REPO}/actions/runs/{os.environ['GITHUB_RUN_ID']}"
    return (
        f"**Dual-MCU Acceptance — {status}**\n\n"
        f"PR #{pr} at `{sha}` · Requested by @{os.environ['GITHUB_ACTOR']} · "
        f"[Workflow run]({run})"
    )


def start(pr: str, sha: str) -> None:
    if open_head(pr) != sha:
        raise SystemExit(
            f"PR #{pr} changed. Review its new head and run mise run test-pr again."
        )
    response = api(f"issues/{pr}/comments", "-f", f"body={comment(pr, sha, 'Running')}")
    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        print(f"comment_id={response['id']}", file=output)


def finish(pr: str, sha: str) -> None:
    result = os.environ["RESULT"]
    status = {"success": "Passed", "cancelled": "Cancelled", "skipped": "Skipped"}.get(
        result, "Failed"
    )
    body = comment(pr, sha, status)
    if api(f"pulls/{pr}")["head"]["sha"] != sha:
        body += "\n\nThe PR head changed. This result does not cover the new revision."
    api(
        f"issues/comments/{os.environ['COMMENT_ID']}",
        "-X",
        "PATCH",
        "-f",
        f"body={body}",
    )


if __name__ == "__main__":
    match sys.argv[1:]:
        case ["dispatch", number]:
            dispatch(number)
        case ["start" | "finish" as action]:
            (start if action == "start" else finish)(
                os.environ["PR"], os.environ["SHA"]
            )
        case _:
            raise SystemExit("Expected dispatch <pr>, start, or finish.")
