"""Shared offline contract examples for the two FT-891 checkouts."""

import tempfile
import unittest
from pathlib import Path

from tools.changelog import read_fragments, render

MODS = {"softkey-pages", "menu-favorites"}
EXAMPLE = """audience = "operator"
section = "Changed"
summary = "The screen now shows which soft-key page is active."
mods = ["softkey-pages"]
"""


def write_fixture(root):
    archive = root / "CHANGELOG.md"
    day = root / "changelog/2026-12-12"
    day.mkdir(parents=True)
    archive.write_text("## 2026-12-12\n- Flasher duplicate.\n")
    (day / "page.toml").write_text(EXAMPLE + 'links = ["https://example.org/pull/1"]\n')
    (day / "developer.toml").write_text(
        EXAMPLE.replace("operator", "developer").replace("The screen", "The test")
    )
    (day / "tools.toml").write_text(
        'audience="developer"\nsection="Fixed"\nsummary="Compiler fix."'
    )
    (day / "all.toml").write_text(
        'audience="operator"\nsection="Added"\nsummary="All operators."\nmods=["*"]'
    )
    (day / "kit.toml").write_text(
        'audience="operator"\nsection="Changed"\nsummary="Kit advice."\nmods=[]'
    )


class ChangelogTests(unittest.TestCase):
    def test_local_operator_ids(self):
        from tools.patch_changelog import mod_ids

        ids = mod_ids()
        self.assertTrue(MODS <= ids)
        self.assertTrue({"shift-multi", "idle-multi"} <= ids)
        self.assertIn("bandupdown", ids)
        self.assertTrue(
            ids.isdisjoint({"ft891_bandupdown", "build-version", "panel-relay"})
        )

    def test_render(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_fixture(root)
            notes = read_fragments(root, MODS)
            self.assertEqual(
                render(notes),
                """# Changelog

Generated from [dated notes](changelog/). [How to contribute](CONTRIBUTING.md#changelog).

## 2026-12-12

### Added

- All operators.

### Changed

- Kit advice.
- The screen now shows which soft-key page is active. <https://example.org/pull/1>
""",
            )
            dev = render(notes, "developer")
            self.assertIn("The test", dev)
            self.assertIn("Compiler fix.", dev)
            self.assertNotRegex(dev, "The screen|Kit advice|duplicate")
            combined = render(notes, "all")
            self.assertEqual(combined.count("\n- "), 5)
            self.assertIn("**developer:** Compiler fix.", combined)
            self.assertIn("**operator:** Kit advice.", combined)

    def test_reject_bad_notes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            day = root / "changelog/2026-12-12"
            day.mkdir(parents=True)
            path = day / "example.toml"
            for invalid in (
                EXAMPLE.replace("Changed", "Other"),
                EXAMPLE.split("\n", 1)[1],
                EXAMPLE.replace("operator", "private"),
                EXAMPLE.replace("operator", "developer").replace(
                    "softkey-pages", "unknown"
                ),
                EXAMPLE.split("summary")[0] + "mods = []",
                'section = "Fixed"\nsummary = "  "\nmods = []',
                EXAMPLE.split("mods")[0],
                EXAMPLE + 'source = "other"',
                EXAMPLE + 'links = "https://example.org/pull/1"',
                EXAMPLE + 'links = ["bad"]',
                *[
                    EXAMPLE.replace('["softkey-pages"]', value)
                    for value in (
                        '"*"',
                        "[1]",
                        '["unknown"]',
                        '["patches/softkey-pages"]',
                        '["softkey-pages", "softkey-pages"]',
                        '["*", "softkey-pages"]',
                    )
                ],
            ):
                with (
                    self.subTest(invalid=invalid),
                    self.assertRaisesRegex(ValueError, "example.toml"),
                ):
                    path.write_text(invalid)
                    read_fragments(root, MODS)
            path.write_text(EXAMPLE)
            for name in ("2026-02-29", "20261212", "2026-1-01"):
                bad = day.rename(day.with_name(name))
                with self.subTest(name=name), self.assertRaisesRegex(ValueError, name):
                    read_fragments(root, MODS)
                bad.rename(day)
