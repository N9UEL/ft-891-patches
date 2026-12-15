"""Check the rendered patch reference and links with the offline suite."""

import re
import tomllib
import unittest
from urllib.parse import unquote, urlsplit

from tools.gen_catalog import render_catalog
from tools.verify_patches import CATALOG_PATH, ROOT


class DocumentationTests(unittest.TestCase):
    def test_catalog_matches_specs(self):
        current = CATALOG_PATH.read_text(encoding="utf-8")
        self.assertEqual(
            current,
            render_catalog(current),
            "Run mise exec -- python -m tools.gen_catalog",
        )

    def test_paired_radio_report(self):
        report = ROOT / "docs/bench-2026-12-12.md"
        earlier, paired = report.read_text(encoding="utf-8").split(
            "## Paired MAIN and PANEL\n"
        )
        self.assertIn("0CC-000QW3", earlier)
        self.assertRegex(earlier, r"[0-9a-f]{64}")
        self.assertIn("0CC-000QC7", paired)
        self.assertNotRegex(paired, r"0CC-000QC7[+]|[0-9a-f]{64}")

        note = ROOT / "changelog/2026-12-12/paired-radio-observations.toml"
        data = tomllib.loads(note.read_text(encoding="utf-8"))
        self.assertEqual(data["audience"], "developer")
        self.assertIn("0CC-000QC7", data["summary"])
        self.assertCountEqual(
            data["mods"],
            [
                "voltmeter",
                "bandupdown",
                "quickdial_fine",
                "key-bus",
                "menu-favorites",
                "dual-tx-meter",
                "band-filters",
                "softkey-pages",
            ],
        )

    def test_quick_tune_radio_note(self):
        # The wattmeter check applies to Quick Tune, not every mod in the report.
        note = ROOT / "changelog/2026-12-13/quick-tune-radio-use.toml"
        data = tomllib.loads(note.read_text(encoding="utf-8"))
        self.assertEqual(data["audience"], "operator")
        self.assertEqual(data["mods"], ["quick-tune"])
        self.assertIn("1.0.0", data["summary"])
        self.assertIn("5 W", data["summary"])
        self.assertIn(
            "https://github.com/rwjblue/ft-891-patches/blob/main/docs/bench-2026-12-13.md",
            data["links"],
        )

    def test_markdown(self):
        for page in [
            *ROOT.glob("*.md"),
            *ROOT.glob("docs/*.md"),
            *CATALOG_PATH.parent.rglob("*.md"),
        ]:
            text = page.read_text(encoding="utf-8")
            with self.subTest(page=str(page.relative_to(ROOT))):
                fences = re.findall(r"^ *```", text, re.MULTILINE)
                self.assertEqual(len(fences) % 2, 0, "Unclosed code block")
            for href in re.findall(r"\]\(([^)\s]+)\)", text):
                link = urlsplit(href)
                if link.scheme or link.netloc:
                    continue
                target = page.parent / unquote(link.path) if link.path else page
                with self.subTest(page=str(page.relative_to(ROOT)), href=href):
                    self.assertTrue(target.exists())
                    if link.fragment and target.suffix == ".md":
                        titles = re.findall(
                            r"^#+ (.+)$",
                            target.read_text(encoding="utf-8"),
                            re.MULTILINE,
                        )
                        anchors = {
                            re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-")
                            for h in titles
                        }
                        self.assertIn(unquote(link.fragment), anchors)
