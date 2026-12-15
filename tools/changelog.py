"""Offline fragment contract shared with ft-891-patches (no sibling required)."""

import re
import tomllib
from collections import defaultdict
from datetime import date
from pathlib import Path

SECTIONS = ("Added", "Changed", "Fixed")


def _read_note(path: Path, mod_ids: set[str]) -> dict:
    if (
        not path.is_file()
        or path.is_symlink()
        or not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*\.toml", path.name)
    ):
        raise ValueError("expected a lowercase descriptive-slug.toml file")
    note = tomllib.loads(path.read_text(encoding="utf-8"))
    if extra := note.keys() - {"audience", "section", "summary", "mods", "links"}:
        raise ValueError(f"unknown fields: {sorted(extra)}")
    if note.get("section") not in SECTIONS:
        raise ValueError(f"section must be one of {SECTIONS}")
    summary = note.get("summary")
    if (
        not isinstance(summary, str)
        or not summary.strip()
        or len(summary.splitlines()) != 1
    ):
        raise ValueError("summary must be a nonempty line")
    audience = note.get("audience")
    if audience not in ("operator", "developer"):
        raise ValueError('audience must be "operator" or "developer"')
    mods = note.get("mods", [] if audience == "developer" else None)
    if not isinstance(mods, list) or not all(isinstance(m, str) for m in mods):
        raise ValueError('mods must be an array of IDs, ["*"] or []')
    if len(set(mods)) != len(mods) or ("*" in mods and mods != ["*"]):
        raise ValueError('mods must be distinct and "*" must stand alone')
    if unknown := set(mods) - mod_ids - {"*"}:
        raise ValueError(f"unknown mod IDs: {sorted(unknown)}")
    links = note.get("links", [])
    if not isinstance(links, list) or not all(
        isinstance(url, str) and re.fullmatch(r"https://[^\s/<>]+/[^\s<>]+", url)
        for url in links
    ):
        raise ValueError("links must be an array of HTTPS links")
    return note


def read_fragments(root: Path, mod_ids: set[str]) -> list[dict]:
    directory = root / "changelog"
    if directory.is_symlink() or not directory.is_dir():
        raise ValueError(f"{directory}: expected a real directory")
    notes = []
    for day in sorted(directory.iterdir(), reverse=True):
        if (
            day.is_symlink()
            or not day.is_dir()
            or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", day.name)
        ):
            raise ValueError(f"{day}: expected a YYYY-MM-DD directory")
        try:
            date.fromisoformat(day.name)
        except ValueError as exc:
            raise ValueError(f"{day}: invalid calendar date") from exc
        for path in sorted(day.iterdir()):
            try:
                notes.append({"date": day.name, **_read_note(path, mod_ids)})
            except ValueError as exc:
                raise ValueError(f"{path}: {exc}") from exc
    return notes


def _reference(url: str) -> str:
    match = re.fullmatch(
        r"https://github\.com/[^/]+/([^/]+)/(?:issues|pull)/(\d+)", url
    )
    if not match:
        return f"<{url}>"
    repo = "" if match[1] == "ft-891-patches" else match[1]
    return f"[{repo}#{match[2]}]({url})"


def render(notes: list[dict], view: str = "operator") -> str:
    groups = defaultdict(lambda: defaultdict(list))
    for note in notes:
        if view != "all" and note["audience"] != view:
            continue
        label = f"**{note['audience']}:** " if view == "all" else ""
        links = "".join(f" {_reference(url)}" for url in note.get("links", []))
        groups[note["date"]][note["section"]].append(
            f"- {label}{note['summary']}{links}"
        )

    blocks = [
        "# Development changelog" if view == "developer" else "# Changelog",
        "Generated from [dated notes](changelog/). [How to contribute](CONTRIBUTING.md#changelog).",
    ]
    for day, sections in groups.items():
        blocks.append(f"## {day}")
        for section in SECTIONS:
            if section in sections:
                blocks.extend((f"### {section}", "\n".join(sections[section])))
    return "\n\n".join(blocks) + "\n"
