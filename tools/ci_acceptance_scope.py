"""Fail-closed PR path classifier for Dual-MCU Acceptance CI."""

from __future__ import annotations

import re
import sys
from collections.abc import Sequence

_ACCEPTANCE_EXEMPT_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"^docs/"),
    re.compile(r"^changelog/"),
    re.compile(
        r"^(?:(?:CHANGELOG(?:\.development)?|README|CONTRIBUTING|AGENTS)\.md|LICENSE(?:\.md)?)$"
    ),
)


def _is_safe_repo_path(path: str) -> bool:
    if not path or path.startswith("/") or "\\" in path or "\0" in path:
        return False
    return not any(seg in ("", ".", "..") for seg in path.split("/"))


def classify_acceptance_scope(changed_paths: Sequence[str]) -> tuple[bool, str | None]:
    """Return ``(run_acceptance, trigger_path)``.

    Fails closed (returns ``True``) on an empty list, any unsafe path, or any
    file outside the explicit docs/changelog allowlist.
    """
    if not changed_paths:
        return True, "<empty changed-file list>"
    for path in changed_paths:
        if not _is_safe_repo_path(path):
            return True, path or "<invalid path>"
        if not any(pat.search(path) for pat in _ACCEPTANCE_EXEMPT_PATTERNS):
            return True, path
    return False, None


def parse_nul_paths(raw: str) -> list[str]:
    if not raw:
        return []
    return [entry for entry in raw.split("\0") if entry]


def main() -> int:
    paths = parse_nul_paths(sys.stdin.read())
    run_acceptance, trigger = classify_acceptance_scope(paths)
    val = "true" if run_acceptance else "false"
    sys.stdout.write(f"run_acceptance={val}\n")
    sys.stderr.write(
        f"acceptance-scope: {len(paths)} changed file(s) -> run_acceptance={val} ({trigger or 'exempt'})\n"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
