"""Acceptance tests for patches/softkey-pages on the full dual-MCU simulator."""

from __future__ import annotations

import json
import tomllib
from pathlib import Path

from tools.acceptance import (
    MAIN_SOFT_KEY_ASSIGNMENTS,
    EmbeddedMainStack,
    RadioTestCase,
    ReportedMainStack,
    lcd_region_diff_count,
)

FIXTURES = Path(__file__).parents[2] / "tests/fixtures/fk-v1"
VECTORS = json.loads((FIXTURES / "vectors.json").read_text())
STOCK = tomllib.loads((FIXTURES / "actions.toml").read_text())["stock"]
FRAM_SKP_BASE = 0x5807


# The old P + page + 6 F-LIST IDs and F + 3 Shift bytes never carry Menu IDs.
OVERRIDES = 0x5B80


def record(slot, index):
    return bytes([ord("K"), slot, index, index ^ 0xFF])


class NumberedKeys:
    def assert_header(self, group):
        row = self.ram(0xFF8CD7)[0]
        self.assertLess(row, 4)
        self.assertEqual(self.panel_ram(0xFF2A91 + row * 50, 10), group.encode())

    def bind(self, page, letter):
        slot = 3 * (page - 1) + "ABC".index(letter)
        before = self.fram(OVERRIDES, 24)
        index = self.menu_state().index
        original = self.lcd()
        self.tap(letter)
        self.assert_header(f"P{page} {letter}? {letter}=OK")
        self.assert_lcd_changed(original, region=(98, 0, 62, 9))
        self.assert_fram(OVERRIDES, before)
        self.tap(letter)
        self.assert_header(f"P{page} {letter} SAVED")
        self.assert_in_menu(index, editing=False)
        expected = bytearray(before)
        expected[4 * slot : 4 * slot + 4] = record(slot, index)
        self.assert_fram(OVERRIDES, bytes(expected))

    def test_all_six_plain_slots_and_stock_replacement(self):
        image = bytearray(self.sim.fram_bytes())
        image[0x156] = 0x84  # saved numbered Menu cursor
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        original = self.ram(MAIN_SOFT_KEY_ASSIGNMENTS, 3)
        self.long_hold("F", hold_ms=2250)
        self.assert_in_menu("16-01", editing=False)
        for page in (1, 2):
            for letter in "ABC":
                self.bind(page, letter)
                if page == 1 or letter != "C":
                    self.turn_multi(1)
            self.tap("F")
            if page == 1:
                self.assert_softkeys("PWR", "AMP", "HFP", board="panel")
                self.assert_ram(MAIN_SOFT_KEY_ASSIGNMENTS, original)
                self.chord("F", "CLAR")
                self.long_hold("F", hold_ms=2250)
                self.assert_in_menu("16-04", editing=False)
        self.assert_softkeys("6SP", "6AP", "6PW", board="panel")
        self.assert_ram(0xFF8DCC, bytes([50, 25, 50, 50, 25, 50]))
        self.power_cycle()
        self.assert_softkeys("6SP", "6AP", "6PW", board="panel")
        self.tap("C")
        if "menu-favorites" in self.patches:
            self.assert_toast("50M PWR", board="panel")
            self.assert_toast("50W", board="panel")
        else:
            self.assert_in_menu("16-06", editing=False)
        self.tap("F")
        for i, letter in enumerate("ABC"):
            # Watch the actual record, not just a change of label.
            self.tap("F")
            self.assert_in_flist()
            self.long_hold(letter)
            self.assert_on_operating_screen()
            self.assert_fram(OVERRIDES + 4 * (3 + i), b"\xff" * 4)
            self.assert_softkey(i, "TNR", board="panel")
        self.power_cycle()
        self.assert_softkeys("TNR", "TNR", "TNR", board="panel")
        self.chord("F", "CLAR")
        self.assert_softkeys("PWR", "AMP", "HFP", board="panel")
        self.tap("B")
        if "menu-favorites" in self.patches:
            self.assert_toast("HF AM PWR", board="panel")
            self.assert_toast("25W", board="panel")
        else:
            self.assert_in_menu("16-02", editing=False)
        self.assert_wdt_healthy()

    def test_prompt_cancels_and_does_not_capture_an_edit(self):
        self.long_hold("F", hold_ms=2250)
        before = self.fram(OVERRIDES, 24)
        self.advance(1000)
        self.assert_header("P1 TAP ABC")
        self.tap("C", hold_ms=70, settle_ms=60)
        self.tap("C", hold_ms=70, settle_ms=260)
        self.assert_fram(OVERRIDES, before)
        self.assert_header("P1 C? C=OK")
        self.advance(2700)
        self.tap("C")
        self.assert_header("P1 C? C=OK")
        self.turn_multi(1)
        self.turn_multi(-1)
        self.tap("C")
        self.assert_header("P1 C? C=OK")
        self.tap("B")
        self.assert_header("P1 B? B=OK")
        self.tap("MULTI")
        self.assert_in_menu("01-01", editing=True)
        self.tap("B")
        self.assert_fram(OVERRIDES, before)
        self.assert_wdt_healthy()


class EmbeddedKeys(EmbeddedMainStack, NumberedKeys, RadioTestCase):
    def test_plain_hfp_width_and_shared_key_across_pages_and_restart(self):
        self.assert_cat("VS;", self.vs_reply, wait_ms=500)
        self.long_hold("F", hold_ms=2250)
        self.turn_multi(0x86)
        self.assert_in_menu("16-03", editing=False)
        shared = self.fram(0x5800, 4)
        self.bind(1, "A")
        self.tap("F")
        self.assert_softkeys("HFP", "SCP", "NB", "CLA", board="panel")
        self.assert_ram(0xFF8DCC, bytes([50, 25, 50]))
        focus = self.ram(0xFF8CED, 4)
        self.tap("A")
        self.assert_on_operating_screen()
        self.assert_toast("HF PWR", board="panel")
        self.assert_toast("50W", board="panel")
        self.assert_cat("EX1603;", "EX1603050;")
        self.turn_multi(-1)
        self.assert_toast("49W", board="panel")
        self.assert_cat("EX1603;", "EX1603049;")
        self.assert_cat("PC;", "PC050;")
        self.tap("MULTI")
        self.assert_ram(0xFF8CED, focus)
        self.chord("F", "CLAR")
        self.assert_softkeys("WDH", "DNR", "MON", "CLA", board="panel")
        self.power_cycle()
        self.assert_softkeys("WDH", "DNR", "MON", "CLA", board="panel")
        self.tap("A")
        self.assertTrue(self.ram(0xFF2031)[0] & 8)
        self.tap("F")
        with self.hold("F"):
            self.assert_softkeys(
                "KEY", "PWR", "BFO", "PG1", inverted=(True,) * 4, board="panel"
            )
        self.chord("F", "A")
        self.assert_toast("KEYER TYPE", board="panel")
        self.tap("F")
        self.chord("F", "CLAR")
        self.power_cycle()
        self.assert_softkey(0, "HFP", board="panel")
        self.tap("A")
        self.assert_toast("49W", board="panel")
        self.tap("F")
        self.chord("F", "A")
        self.assert_toast("KEYER TYPE", board="panel")
        self.assert_fram(0x5800, shared)
        self.assert_wdt_healthy()

    def test_long_hold_preserves_shift_gesture_even_after_a_preview(self):
        self.long_hold("F", hold_ms=2250)
        self.turn_multi(0x62)
        self.tap("A")
        self.assert_header("P1 A? A=OK")
        self.long_hold("A", hold_ms=1250)
        self.assert_fram(0x5800, b"F\x62\x84\x62")
        self.assert_fram(OVERRIDES, b"\xff" * 24)
        self.tap("F")
        self.chord("F", "A")
        self.assert_toast("SSB BFO", board="panel")
        self.assert_toast("AUTO", board="panel")
        self.assert_wdt_healthy()

    def test_restoring_the_same_underlying_function_and_focus(self):
        image = bytearray(self.sim.fram_bytes())
        image[OVERRIDES : OVERRIDES + 4] = record(0, 0x86)
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        self.tap("C")  # NB, then close the box; retain normal C focus
        self.tap("F")
        focus = self.ram(0xFF8CED, 4)
        self.assertEqual(focus[0] & 3, 2)
        self.tap("A")
        self.assert_toast("HF PWR", board="panel")
        self.tap("MULTI")
        self.assert_ram(0xFF8CED, focus)
        self.tap("F")
        self.assert_in_flist()
        self.turn_multi(9)  # SFT was already underneath the menu key
        self.long_hold("A")
        self.assert_softkey(0, "SFT", board="panel")
        self.assert_fram(OVERRIDES, b"\xff" * 4)
        self.power_cycle()
        self.assert_softkey(0, "SFT", board="panel")
        self.assert_wdt_healthy()

    def test_tx_never_recalls_or_dispatches_the_hidden_key(self):
        image = bytearray(self.sim.fram_bytes())
        image[OVERRIDES : OVERRIDES + 8] = record(0, 0x84) + record(1, 0x0C)
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        self.cat("FA014200000;")
        self.ptt(True)
        self.assertTrue(self.ram(0xFF2011)[0] & 0x80)
        self.tap("A")
        self.tap("B")
        self.turn_multi(-1)
        self.assert_ram(0xFF9060, bytes(4))
        self.assertFalse(self.menu_state().open)
        self.assertFalse(self.ram(0xFF202B)[0] & 2)  # no underlying scope
        self.ptt(False)
        self.assert_cat("PC;", "PC050;")
        self.tap("A")
        self.assert_toast("HF SSB PWR", board="panel")
        self.ptt(True)
        self.assert_ram(0xFF9060, bytes(4))
        self.ptt(False)
        self.assert_wdt_healthy()


class CurrentPage:
    def test_same_assignments_still_show_current_page_after_restart(self):
        # Use an existing 0.1-format bank. No new flag or migration on boot.
        keys = self.ram(MAIN_SOFT_KEY_ASSIGNMENTS, 3)
        bank = b"P\x00" + keys * 2
        fram = bytearray(self.sim.fram_bytes())
        fram[FRAM_SKP_BASE : FRAM_SKP_BASE + 8] = bank
        self.sim.load_fram(bytes(fram))
        self.power_cycle()
        labels = tuple(k.label for k in self.softkeys(board="panel")[:3])

        def check_page(page):
            self.assert_on_operating_screen()
            self.assert_softkeys(*labels, "CLA", board="panel")
            self.assert_fram(FRAM_SKP_BASE, bytes([0x50, page - 1]) + keys * 2)
            badge = b"\xa0P1 " if page == 1 else b"\xa0P2 "
            self.assertEqual(self.operating_payload(board="panel")[72:76], badge)
            screen = self.lcd()
            with self.hold("F"):
                self.assertEqual(self.operating_payload(board="panel")[72:76], badge)
                self.assert_softkey(3, f"PG{3 - page}", inverted=True, board="panel")
            self.assert_lcd_unchanged(screen)
            return screen

        first = check_page(1)
        self.chord("F", "CLAR")
        second = check_page(2)
        # Only the digit changes on the real 160x48 PANEL framebuffer.
        digit = lcd_region_diff_count(first, second, region=(10, 33, 5, 5))
        self.assertGreater(digit, 0)
        self.assertEqual(lcd_region_diff_count(first, second), digit)
        self.power_cycle()
        self.assertEqual(check_page(2), second)
        self.chord("F", "CLAR")
        self.assertEqual(check_page(1), first)


class ReportedPageTests(ReportedMainStack, CurrentPage, RadioTestCase):
    pass


class SoftkeyPagesAcceptanceTests(CurrentPage, NumberedKeys, RadioTestCase):
    patches = ("key-bus", "softkey-pages")

    def test_fk_pages_without_handler(self):
        image = self.sim.fram_bytes()
        self.assert_cat("FK01C,00;", "?;")
        self.assert_cat("FK01W,PAGES,P1A,MENU:1603;", "?;")
        self.assertEqual(self.sim.fram_bytes(), image)

    def test_without_live_handler_and_with_invalid_neighbors(self):
        image = bytearray(self.sim.fram_bytes())
        image[OVERRIDES : OVERRIDES + 12] = (
            record(0, 0x86) + record(0, 0x84) + b"K\x02\x86\x00"
        )
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        self.assert_softkeys("HFP", "SCP", "NB", board="panel")
        self.tap("A")
        self.assert_in_menu("16-03", editing=False)
        self.turn_multi(-1)
        self.assert_in_menu("16-02", editing=False)
        self.assert_ram(0xFF8DCC, bytes([50, 25, 50]))
        self.assert_fram(OVERRIDES, image[OVERRIDES : OVERRIDES + 12])
        self.assert_wdt_healthy()

    def test_shift_preview_and_page_toggle_between_page1_and_page2(self) -> None:
        self.assert_on_operating_screen()
        page1_labels = tuple(k.label for k in self.softkeys()[:3])

        # On Page 1, holding [F] previews inverted "PG2" above [CLAR].
        with self.hold("F"):
            self.assert_softkey(3, "PG2", inverted=True)
            self.assert_softkey(3, "PG2", inverted=True, board="panel")

        # [F] + [CLAR] flips to Page 2 default soft keys: WDH, DNR, MON.
        self.chord("F", "CLAR")
        self.assert_on_operating_screen()
        self.assert_softkeys("WDH", "DNR", "MON")
        self.assert_softkeys("WDH", "DNR", "MON", board="panel")

        # On Page 2, holding [F] previews inverted "PG1" above [CLAR].
        with self.hold("F"):
            self.assert_softkey(3, "PG1", inverted=True)

        # Flipping back restores the original Page 1 soft keys.
        self.chord("F", "CLAR")
        self.assert_on_operating_screen()
        self.assert_softkeys(*page1_labels)

    def test_status_and_scope_do_not_accumulate_page_badges(self) -> None:
        self.assert_softkey(1, "SCP")
        self.tap("B")
        self.advance(500)
        self.assertTrue(self.ram(0xFF202B)[0] & 2)
        # Scope can reuse the previous RX payload across multiple frames.
        self.assertLessEqual(
            self.operating_payload(board="panel")[56:76].count(b"\xa0P"), 1
        )

    def test_monitor_badge_and_f_list(self) -> None:
        self.chord("F", "CLAR")
        self.tap("C")
        self.assertEqual(
            self.operating_payload(board="panel")[68:76], b"\xc0MON\xa0P2 "
        )
        self.tap("F")  # close MON
        self.tap("F")  # open F-LIST
        self.assertEqual(
            self.operating_payload(board="panel")[68:76], b"\xc0MON" + bytes(4)
        )

    def test_active_page_persists_across_power_cycle(self) -> None:
        self.chord("F", "CLAR")
        self.assert_softkeys("WDH", "DNR", "MON")
        # FRAM header: magic 'P' (0x50), active_page = 1.
        self.assert_fram(FRAM_SKP_BASE, bytes([0x50, 0x01]))

        self.power_cycle()
        self.assert_softkeys("WDH", "DNR", "MON")
        with self.hold("F"):
            self.assert_softkey(3, "PG1", inverted=True)

    def test_tx_started_while_f_held_blocks_page_flip(self) -> None:
        self.cat("FA014200000;MD02;")
        before = self.fram(FRAM_SKP_BASE, 8), self.fram(0x16E, 3)
        with self.hold("F"):
            self.ptt()
            self.assertTrue(self.ram(0xFF2011)[0] & 0x80)
            self.assertNotIn(b"\xa0P", self.operating_payload(board="panel")[56:76])
            self.tap("CLAR")
        self.ptt(False)
        self.assertEqual((self.fram(FRAM_SKP_BASE, 8), self.fram(0x16E, 3)), before)

    def _set_main_ram(self, addr: int, data: bytes) -> None:
        # RadioSim has no RAM setter. Locate MAIN RAM by content, not by offsets
        # into the simulator's private snapshot layout. Never persist the snapshot.
        snapshot = bytearray(self.sim.snapshot())
        base = 0xFF2000
        block = self.ram(base, 0x600)
        self.assertEqual(snapshot.count(block), 1)
        pos = snapshot.index(block) + addr - base
        snapshot[pos : pos + len(data)] = data
        self.sim.restore(bytes(snapshot))
        self.assert_ram(addr, data)

    def test_version_info_blocks_key_bus_preview_and_chord(self) -> None:
        # Isolate Version Info from the normal menu guard (which also blocks Shift).
        before = self.fram(FRAM_SKP_BASE, 8)
        self._set_main_ram(0xFF2045, bytes([self.ram(0xFF2045)[0] | 2]))
        with self.hold("F"):
            self.assertTrue(self.ram(0xFF2045)[0] & 2)
            self.assertNotEqual(self.softkeys()[3].label, "PG2")
            self.tap("CLAR")
        self.assertEqual(self.fram(FRAM_SKP_BASE, 8), before)

    def test_page_flip_closes_width_bar(self) -> None:
        self.chord("F", "CLAR")
        self.assert_softkey(0, "WDH")
        self.tap("A")
        self.assertTrue(self.ram(0xFF2031)[0] & 8)
        self.assertNotEqual(self.ram(0xFF247E, 2), bytes(2))
        timer = self.ram(0xFF247E, 2)
        self.tap("F")  # stock dismisses the bar on the first press
        with self.hold("F"):
            self.assert_softkey(3, "PG1", inverted=True)
            # Re-arm the auxiliary bar between the two keys of the chord.
            self._set_main_ram(0xFF247E, timer)
            self._set_main_ram(0xFF2031, bytes([self.ram(0xFF2031)[0] | 8]))
            self.tap("CLAR")
        self.assert_fram(FRAM_SKP_BASE, bytes([0x50, 0]))
        self.assertFalse(self.ram(0xFF2031)[0] & 8)
        self.assert_ram(0xFF247E, bytes(2))

    def test_plain_clar_remains_stock_and_does_not_flip_pages(self) -> None:
        page1_labels = tuple(k.label for k in self.softkeys()[:3])
        self.tap("CLAR")
        self.assert_on_operating_screen()
        self.assert_softkeys(*page1_labels, "CLA", board="panel")
        payload = self.operating_payload(board="panel")
        self.assertTrue(payload[6] & 0x80)
        self.assertEqual(payload[72:76], b"\xa0P1 ")


class PagesCATTests(RadioTestCase):
    patches = ("key-bus", "display-bus", "menu-favorites", "softkey-pages")

    def check_binding(self, slot, value, *, write_bytes=0):
        writes = self.sim.status().fram_write_count
        reply = f"FK01V,PAGES,{slot},{value};"
        self.assert_cat(
            f"FK01Q,PAGES,{slot},{value};", f"FK01Q,PAGES,{slot},{value},Y;"
        )
        for _ in range(2):
            self.assert_cat(f"FK01W,PAGES,{slot},{value};", reply)
            self.assert_cat(f"FK01R,PAGES,{slot};", reply)
        self.assertEqual(self.sim.status().fram_write_count, writes + write_bytes)

    def test_fk_pages_active_and_inactive_then_restart(self):
        image = bytearray(self.sim.fram_bytes())
        self.check_binding("P2A", "FUNC:10")
        self.check_binding("P1A", "FUNC:09")
        self.assertEqual(self.sim.fram_bytes(), image)
        self.check_binding("P1A", "FUNC:10", write_bytes=2)
        image[0x16E] = 10
        self.assertEqual(self.sim.fram_bytes(), image)
        self.check_binding("P2B", "FUNC:00", write_bytes=8)
        image[FRAM_SKP_BASE : FRAM_SKP_BASE + 8] = bytes([0x50, 0, 10, 13, 8, 10, 0, 3])
        self.assertEqual(self.sim.fram_bytes(), image)
        self.check_binding("P2C", "FUNC:18", write_bytes=1)
        image[FRAM_SKP_BASE + 7] = 18
        self.check_binding("P1B", "MENU:1603", write_bytes=4)
        image[OVERRIDES + 4 : OVERRIDES + 8] = record(1, 0x86)
        self.assertEqual(self.sim.fram_bytes(), image)
        self.assert_softkeys("WDH", "HFP", "NB", board="panel")
        self.power_cycle()
        self.assert_softkeys("WDH", "HFP", "NB", board="panel")
        self.chord("F", "CLAR")
        self.assert_softkeys("WDH", "TNR", "MOX", board="panel")
        self.check_binding("P1B", "FUNC:13", write_bytes=4)
        self.check_binding("P2C", "MENU:1601", write_bytes=4)
        self.check_binding("P2C", "FUNC:03", write_bytes=6)
        self.check_binding("P1A", "FUNC:09", write_bytes=1)
        self.assert_softkeys("WDH", "TNR", "MON", board="panel")
        self.power_cycle()
        self.assert_softkeys("WDH", "TNR", "MON", board="panel")
        self.chord("F", "CLAR")
        self.assert_softkeys("SFT", "SCP", "NB", board="panel")
        self.assert_wdt_healthy()

    def test_fk_pages_bounded_discovery_and_busy_precedence(self):
        image = self.sim.fram_bytes()
        writes = self.sim.status().fram_write_count
        for slot in ("P1A", "P1B", "P1C", "P2A", "P2B", "P2C"):
            self.assert_cat(f"FK01A,PAGES,{slot},000;", f"FK01A,PAGES,{slot},000,END;")
            self.assert_cat(f"FK01A,PAGES,{slot},999;", "FK01E,CURSOR;")
        blocked = VECTORS["blocked"]
        self.assert_cat(blocked["request"], blocked["error"])
        for action in (
            "MENU:0001",
            "MENU:1624",
            "FUNC:43",
            "FUNC:99",
            "TOOL:NEW",
            "PAGE:MODS",
        ):
            self.assert_cat(
                f"FK01Q,PAGES,P1B,{action};", f"FK01Q,PAGES,P1B,{action},N;"
            )
            self.assert_cat(f"FK01W,PAGES,P1B,{action};", "FK01E,VALUE;")
        for slot in ("A", "P1", "P1D", "P0A", "P2CC", "P3C", "A2A"):
            self.assert_cat(f"FK01W,PAGES,{slot},FUNC:00;", "FK01E,SLOT;")
        with self.hold("F"):
            for body in (
                "C,00",
                "A,PAGES,P2C,000",
                "R,PAGES,P1A",
                "Q,PAGES,P1B,MENU:0101",
                "W,PAGES,P1C,FUNC:18",
                "W,PAGES,P2A,MENU:1603",
                "R,PAGES,P3A",
            ):
                self.assert_cat(f"FK01{body};", "FK01E,BUSY;")
            self.assert_cat("FK01W,PAGES,P3A,MENU:123;", "FK01E,FORMAT;")
        self.assertEqual(self.sim.fram_bytes(), image)
        self.assertEqual(self.sim.status().fram_write_count, writes)

    def test_fk_pages_panel_rebind_is_live_before_snapshot(self):
        self.chord("F", "CLAR")
        saved = self.fram(FRAM_SKP_BASE, 8)
        self.check_binding("P2B", "MENU:1603", write_bytes=4)
        self.tap("F")
        self.assert_in_flist()
        self.assert_cat("FK01W,PAGES,P1A,FUNC:18;", "FK01E,BUSY;")
        self.long_hold("B")
        self.assert_cat("FK01R,PAGES,P2B;", "FK01V,PAGES,P2B,FUNC:00;")
        self.assert_fram(FRAM_SKP_BASE, saved)
        self.check_binding("P1B", "FUNC:10", write_bytes=1)
        self.power_cycle()
        self.assert_cat("FK01R,PAGES,P2B;", "FK01V,PAGES,P2B,FUNC:00;")
        self.long_hold("F", hold_ms=2250)
        self.assert_in_menu("01-01", editing=False)
        self.tap("B")
        self.assert_cat("FK01W,PAGES,P2B,FUNC:10;", "FK01E,BUSY;")
        self.tap("B")
        self.tap("F")
        self.assert_cat("FK01R,PAGES,P2B;", "FK01V,PAGES,P2B,MENU:0101;")
        self.chord("F", "CLAR")
        self.assert_cat("FK01R,PAGES,P1B;", "FK01V,PAGES,P1B,FUNC:10;")
        self.check_binding("P2B", "FUNC:03", write_bytes=5)
        self.assert_fram(OVERRIDES + 16, b"\xff" * 4)
        self.chord("F", "CLAR")
        self.assert_softkeys("WDH", "MON", "MON", board="panel")
        self.assert_wdt_healthy()

    def test_fk_pages_unavailable_unknown_and_damaged_records_on_upgrade(self):
        image = bytearray(self.sim.fram_bytes())
        image[FRAM_SKP_BASE : FRAM_SKP_BASE + 8] = b"P\x01\x01\x02\xff\x04\x05\x06"
        image[OVERRIDES : OVERRIDES + 12] = b"K\x00\x86\x00M\x01\xa1\x00M\x02\xfe\x01"
        for slot, code in enumerate((0xA0, 0xA1, 0xA2), 3):
            image[OVERRIDES + 4 * slot : OVERRIDES + 4 * slot + 4] = bytes(
                [ord("M"), slot, code, code ^ 255]
            )
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        self.assert_softkeys("SFT", "N/A", "N/A", board="panel")
        before = bytearray(self.sim.fram_bytes())
        writes = self.sim.status().fram_write_count
        self.assert_cat("FK01R,PAGES,P1A;", "FK01V,PAGES,P1A,FUNC:09;")
        self.assert_cat("FK01R,PAGES,P1B;", "FK01E,SAVE;")
        self.assert_cat("FK01R,PAGES,P1C;", "FK01E,SAVE;")
        for bank, slot, _, _, request, reply in VECTORS["bindings"]:
            if bank == "pages":
                self.assert_cat(f"FK01R,PAGES,{slot};", reply)
                self.assert_cat(request, "FK01E,VALUE;")
        self.assertEqual(self.sim.fram_bytes(), before)
        self.assertEqual(self.sim.status().fram_write_count, writes)
        self.check_binding("P1B", "MENU:1603", write_bytes=4)
        self.check_binding("P1C", "FUNC:08", write_bytes=4)
        before[OVERRIDES + 4 : OVERRIDES + 12] = record(1, 0x86) + b"\xff" * 4
        self.assertEqual(self.sim.fram_bytes(), before)
        self.check_binding("P2C", "FUNC:00", write_bytes=12)
        self.power_cycle()
        self.assert_softkeys("SFT", "HFP", "NB", board="panel")
        self.chord("F", "CLAR")
        self.assert_softkeys("N/A", "N/A", "TNR", board="panel")
        self.assert_wdt_healthy()

    def test_fk_pages_every_stock_action_and_all_six_overrides(self):
        menus = [
            f"MENU:{section:02}{row:02}"
            for section, count in enumerate(STOCK["menu_counts"], 1)
            for row in range(1, count + 1)
        ]
        image = bytearray(self.sim.fram_bytes())
        active = self.ram(0xFF241C)
        for index, action in enumerate(menus):
            n = index % 6
            slot = f"P{n // 3 + 1}{'ABC'[n % 3]}"
            self.assert_cat(
                f"FK01Q,PAGES,{slot},{action};",
                f"FK01Q,PAGES,{slot},{action},Y;",
                wait_ms=80,
            )
            self.assert_cat(
                f"FK01W,PAGES,{slot},{action};",
                f"FK01V,PAGES,{slot},{action};",
                wait_ms=80,
            )
            image[OVERRIDES + n * 4 : OVERRIDES + n * 4 + 4] = record(n, index)
            self.assertEqual(self.sim.fram_bytes(), image)
        for code in STOCK["functions"].values():
            value = f"FUNC:{code:02}"
            self.assert_cat(
                f"FK01Q,PAGES,P1C,{value};", f"FK01Q,PAGES,P1C,{value},Y;", wait_ms=80
            )
            self.assert_cat(
                f"FK01W,PAGES,P1C,{value};", f"FK01V,PAGES,P1C,{value};", wait_ms=80
            )
            image[OVERRIDES + 8 : OVERRIDES + 12] = b"\xff" * 4
            image[0x170] = code
            self.assertEqual(self.sim.fram_bytes(), image)
            self.assert_ram(0xFF241C, active)
            self.assertFalse(self.dsp().tx_active)
        self.assert_on_operating_screen()
        self.assert_wdt_healthy()
