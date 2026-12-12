"""Check patch notes against local metadata, without the study checkout."""

import tomllib
from pathlib import Path

from tools.changelog import render

ROOT = Path(__file__).resolve().parents[1]


def mod_ids() -> set[str]:
    local = {spec.parent.name for spec in (ROOT / "patches").glob("*/patch.toml")}
    # These ship automatically, not as operator-selectable build-code bits.
    local -= {"build-version", "panel-relay"}
    metadata = tomllib.loads((ROOT / "data/891flash.toml").read_text(encoding="utf-8"))
    return local | {
        key.removeprefix("ft891_") for key in metadata["recommended_sha256"]
    }


if __name__ == "__main__":
    try:
        print(render(ROOT / "CHANGELOG.md", mod_ids()), end="")
    except (OSError, ValueError) as exc:
        raise SystemExit(str(exc)) from exc
