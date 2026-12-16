"""Check patch notes against local metadata, without the study checkout."""

import argparse
import tomllib
from pathlib import Path

from tools.changelog import read_fragments, render
from tools.patchbuild import read_spec

ROOT = Path(__file__).resolve().parents[1]


def mod_ids() -> set[str]:
    paths = sorted((ROOT / "patches").glob("*/patch.toml"))
    local = {spec.parent.name for spec in paths}
    metadata = tomllib.loads((ROOT / "data/891flash.toml").read_text(encoding="utf-8"))
    ids = local | {key.removeprefix("ft891_") for key in metadata["recommended_sha256"]}
    # Historical notes retain the ID in use at publication time.
    for spec in paths:
        for alias in read_spec(spec).aliases:
            if alias in ids:
                raise ValueError(f"{spec}: duplicate mod ID or alias {alias!r}")
            ids.add(alias)
    # These ship automatically, not as operator-selectable build-code bits.
    return ids - {"build-version", "panel-relay"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    options = parser.add_mutually_exclusive_group()
    options.add_argument("--developer", action="store_true")
    options.add_argument("--all", action="store_true")
    options.add_argument("--write", action="store_true")
    args = parser.parse_args()
    try:
        notes = read_fragments(ROOT, mod_ids())
        if args.write:
            (ROOT / "CHANGELOG.md").write_text(render(notes), encoding="utf-8")
            (ROOT / "CHANGELOG.development.md").write_text(
                render(notes, "developer"), encoding="utf-8"
            )
        else:
            view = "developer" if args.developer else "all" if args.all else "operator"
            print(render(notes, view), end="")
    except (OSError, ValueError) as exc:
        raise SystemExit(str(exc)) from exc
