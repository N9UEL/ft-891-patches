"""MODS navigation with real tools and simulation-only fixtures."""

import tempfile
from dataclasses import replace
from pathlib import Path

from tools.acceptance import RadioTestCase
from tools.patchbuild import Place, Ptr, binutils_dir, link_target, read_spec

BASE = ("key-bus", "lifecycle-bus", "function-pages")
PAGE = 0xFF8CF1
STATE = 0xFF9050
GRID = 0xFF2A19
PROBE = 0xFF9054  # Test-only selected ID and call counter


def with_tools(session, patches, slots):
    main, panel = session.build_stack(patches)
    image = bytearray(main)
    root = Path(__file__).resolve().parent
    target = read_spec(root / "patch.toml").targets["main"]
    fixture = replace(
        target,
        places=(Place(0x49800, ("probe.s",), (), "erased", None),),
        hooks=(),
        ptrs=tuple(Ptr(0x49000 + slot * 4, name, "erased") for slot, name in slots),
        symbols={"probe_selected": PROBE, "probe_calls": PROBE + 1},
    )
    with tempfile.TemporaryDirectory() as tmp:
        for region in link_target(
            fixture, root, binutils_dir(), None, Path(tmp) / "fixture"
        ):
            span = slice(region.address, region.address + len(region.data))
            if image[span] != b"\xff" * len(region.data):
                raise ValueError("tool fixture collision")
            image[span] = region.data
    return session.snapshot_images(bytes(image), panel)[0]


class EmptyPages(RadioTestCase):
    patches = BASE

    def test_no_entries_is_stock(self):
        def walk():
            for _ in range(4):
                self.tap("F")
                yield self.lcd(), self.ram(PAGE, 8)
            yield self.sim.fram_bytes(), self.sim.status().fram_write_count

        actual = list(walk())
        self.assert_ram(STATE, bytes(3))
        self.sim.restore(self._session.boot_snapshot(BASE[:-1])[0])
        self.assertEqual(actual, list(walk()))


class TwoTools(RadioTestCase):
    patches = (
        *BASE,
        "scratch-bus",
        "tx-bus",
        "quick-tune",
        "atas-tune",
        "display-bus",
        "menu-favorites",
        "idle-multi",
        "softkey-pages",
    )

    @classmethod
    def stack_snapshot(cls, session):
        return with_tools(session, cls.patches, [(0, "_sweep")])

    def open_page(self):
        self.assert_ram(STATE, bytes([0, 0, 2]))
        for _ in range(4):
            self.tap("F")
        self.assert_in_flist()
        self.assertEqual(
            self.panel_ram(GRID, 31),
            b"\0\x05\0" + b"MODS".ljust(16) + b"\x05SWEEP\x05QTUNE",
        )

    def test_full_stack_turn_select_and_wrap(self):
        self.cat("FA014200000;MD02;")
        self.open_page()
        before = self.sim.fram_bytes()
        writes = self.sim.status().fram_write_count
        first = self.lcd()
        self.turn_multi(-1)
        self.assertEqual(self.panel_ram(GRID), b"\x01")
        self.assertNotEqual(self.lcd(), first)
        self.tap("MULTI")
        self.assert_ram(0xFF9034, b"\x03")
        self.assertTrue(self.dsp().tx_active)
        self.tap("F")
        self.assert_ram(0xFF9034, b"\0")
        self.assert_on_operating_screen()
        self.assertEqual(self.sim.status().fram_write_count, writes)
        self.assertEqual(self.sim.fram_bytes(), before)
        self.tap("F")  # last real page
        self.tap("F")
        self.assert_ram(STATE, bytes([1, 1, 2]))
        writes = self.sim.status().fram_write_count
        self.turn_multi(1)
        self.assertEqual(self.lcd(), first)
        self.long_hold("MULTI")
        self.assert_ram(PROBE, bytes([1, 1]))
        self.assert_ram(PAGE, b"\x02")
        self.assertEqual(self.sim.status().fram_write_count, writes)
        self.assertEqual(self.sim.fram_bytes(), before)
        self.assert_ram(0xFF909A, b"\x01")  # scratch is still FREE
        self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 3, 10), b"FUNCTION-1")
        self.assert_ram(PAGE, b"\0")

    def test_no_hidden_assignment_or_chord_and_long_f_closes(self):
        self.open_page()
        before = self.sim.fram_bytes()
        for key in ("A", "B", "C"):
            self.long_hold(key)
            self.chord("F", key)
        for key in ("MULTI", "QMB", "AB", "CLAR"):
            self.chord("F", key)
            self.assertFalse(self.dsp().tx_active)
        self.assert_ram(PROBE, bytes(2))
        self.assertEqual(self.sim.fram_bytes(), before)
        self.assertEqual(self.panel_ram(GRID + 3, 4), b"MODS")
        self.long_hold("F")
        self.assert_on_operating_screen()
        self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 3, 10), b"CW SETTING")

    def test_selection_and_shift_turn_never_request_tx(self):
        self.open_page()
        before = self.sim.fram_bytes()
        # Sample requests through the gesture, not just the settled LED.
        for key in ("MULTI", "F"):
            self.sim.key_down(key)
            for ms in range(450):
                if ms == 100 and key == "F":
                    self.sim.turn_multi(1, step_ms=1)
                if ms == 240:
                    self.sim.key_up(key)
                self.advance(1)
                self.assertEqual(self.ram(0xFF2018)[0] & 0x4F, 0)  # MOX/REQ/VOX
                self.assertEqual(self.ram(0xFF201C)[0] & 0x80, 0)  # TXW
                self.assert_ram(0xFF23FC, b"\0")  # sequencer
                self.assert_ram(0xFF9034, b"\0")  # Quick Tune
        self.assert_ram(PROBE, bytes([1, 1]))
        self.assert_ram(STATE, bytes([1, 0, 2]))
        self.assertEqual(self.sim.fram_bytes(), before)

    def test_restart_restores_stock_cursor(self):
        self.open_page()
        self.turn_multi(1)
        before = self.fram(0x16E, 12)
        self.power_cycle()
        self.assert_ram(STATE, bytes([0, 0, 2]))
        self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 3, 10), b"CW SETTING")
        self.assertEqual(self.fram(0x16E, 12), before)

    def test_all_optional_page_combinations(self):
        for bits in range(8):
            with self.subTest(bits=bits):
                self.sim.restore(self._boot_snapshot)
                image = bytearray(self.sim.fram_bytes())
                image[0x220] = (image[0x220] & 0x1F) | (bits << 5)
                self.sim.load_fram(bytes(image))
                self.power_cycle()
                pages = [0, 1, 2] + [p for p in (3, 4, 5) if bits & (1 << (5 - p))]
                for page in pages:
                    self.tap("F", settle_ms=170)
                    self.assert_ram(PAGE, bytes([page]))
                    self.assertEqual(self.panel_ram(GRID + 1), bytes([page]))
                writes = self.sim.status().fram_write_count
                self.tap("F")
                self.assertEqual(self.panel_ram(GRID + 3, 4), b"MODS")
                self.assert_ram(PAGE, bytes([pages[-1]]))
                self.assertEqual(self.sim.status().fram_write_count, writes)
                self.tap("F")
                self.assertEqual(self.panel_ram(GRID + 3, 10), b"FUNCTION-1")


class ProfileSubpage(RadioTestCase):
    patches = (*TwoTools.patches, "profiles")

    @classmethod
    def stack_snapshot(cls, session):
        return with_tools(session, cls.patches, [(5, "_sweep")])

    def test_back_returns_to_profl_between_two_other_tools(self):
        for _ in range(4):
            self.tap("F")
        self.turn_multi(1)
        root = self.lcd()
        before = self.sim.fram_bytes()
        self.assertEqual(self.panel_ram(GRID + 25, 6), b"\x85PROFL")  # inverted
        self.long_hold("MULTI")
        self.assertEqual(self.panel_ram(GRID + 3, 16), b"PROFILE 1: EMPTY")
        self.turn_multi(-1)
        self.assertEqual(self.panel_ram(GRID + 3, 16), b"PROFILE 4: EMPTY")
        self.tap("F")
        self.assertEqual(self.lcd(), root)
        self.assert_ram(STATE, bytes([1, 1, 3]))
        self.turn_multi(1)
        self.tap("MULTI")
        self.assert_ram(PROBE, bytes([1, 1]))
        self.assert_ram(0xFF909A, b"\x01")  # scratch still FREE
        self.assertEqual(self.sim.fram_bytes(), before)
        self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 3, 10), b"FUNCTION-1")


class SixTools(RadioTestCase):
    patches = BASE

    @classmethod
    def stack_snapshot(cls, session):
        return with_tools(
            session,
            cls.patches,
            [(i, "_qtune" if i % 2 else "_sweep") for i in range(6)],
        )

    def test_two_rows_and_remembered_cursor(self):
        for _ in range(4):
            self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 1), b"\x02")
        for index, slot in enumerate((0, 1, 2, 5, 6, 7)):
            expected = b"\x05QTUNE" if index % 2 else b"\x05SWEEP"
            self.assertEqual(self.panel_ram(GRID + 19 + slot * 6, 6), expected)
        frames = set()
        for i in range(6):
            self.assertEqual(self.panel_ram(GRID), bytes([i]))
            frames.add(self.lcd())
            self.turn_multi(1)
        self.assertEqual(len(frames), 6)
        self.turn_multi(-1)
        self.assertEqual(self.panel_ram(GRID), b"\x05")
        for _ in range(4):
            self.tap("F")
        self.assertEqual(self.panel_ram(GRID), b"\x05")
        self.tap("MULTI")
        self.assert_ram(PROBE, bytes([2, 1]))
