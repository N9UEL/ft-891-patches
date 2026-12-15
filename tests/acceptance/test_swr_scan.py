"""Run the automatic sweep on MAIN + PANEL in memory. No radio build."""

import tempfile
from dataclasses import replace
from pathlib import Path

from tools.acceptance import UPSTREAM_RECOMMENDED, RadioTestCase, _apply_region_checked
from tools.check_allocations import validate_allocations
from tools.patchbuild import ROOT, binutils_dir, link_target, read_spec

FIXTURE = Path(__file__).with_name("swr-scan") / "fixture.toml"

BASE = (
    "key-bus",
    "lifecycle-bus",
    "function-pages",
    "tx-bus",
    "scratch-bus",
    "swr-meter",
    "swr-replay",
)
TOKEN, PHASE, TRACE = 0xFF9058, 0xFF905C, 0xFF909C
TX, SEQ, BUS, GRID = 0xFF23A6, 0xFF23FC, 0xFF9034, 0xFF2A19


class ScanStack(RadioTestCase):
    patches = BASE
    point_extension = True

    @classmethod
    def stack_snapshot(cls, session):
        validate_allocations([*(ROOT / "patches").glob("*/patch.toml"), FIXTURE])
        main, panel = session.build_stack(
            [
                name
                for name in cls.patches
                if not cls.point_extension or name != "tx-bus"
            ],
            cls.upstream_patches,
        )
        image, written = bytearray(main), bytearray(len(main))
        fixture = read_spec(FIXTURE)
        bus = read_spec(ROOT / "patches/tx-bus/patch.toml").targets["main"]
        pages = read_spec(ROOT / "patches/function-pages/patch.toml").targets["main"]
        scan = fixture.targets["main"]
        scan = replace(
            scan,
            symbols={
                **scan.symbols,
                "tx_busy": bus.symbols["txb_active"],
                "fp_active": pages.symbols["fp_active"],
                "fp_cursor": pages.symbols["fp_cursor"],
            },
        )
        # Keep stock symbols and both hooks. Only this test assembles the
        # second owner. Never patch an already installed provider in place.
        abi, entry = bus.places
        bus = replace(bus, places=(abi, replace(entry, sources=("point.s",), size=860)))
        targets = [("scan", scan)]
        if cls.point_extension:
            targets.append(("point", bus))
        with tempfile.TemporaryDirectory() as tmp:
            for name, target in targets:
                for region in link_target(
                    target, fixture.root, binutils_dir(), None, Path(tmp) / name
                ):
                    if not region.erased:
                        start = region.address
                        region = replace(
                            region,
                            expect=session.stock_main[start : start + len(region.data)],
                        )
                    _apply_region_checked(
                        image, written, region, board="main", owner=name
                    )
        return session.snapshot_images(bytes(image), panel)[0]

    def setUp(self):
        super().setUp()
        # Distinct synthetic 5/10/20/50/100 W curves, not hardware settings.
        fram = bytearray(self.sim.fram_bytes())
        for band in range(12):
            offset = 0x5A + 15 * band
            fram[offset : offset + 15] = bytes(
                [0xC0] * 3 + [0x90] * 3 + [0x60] * 3 + [0x40] * 3 + [0x20] * 3
            )
        fram[0xE3] = 128
        self.sim.load_fram(bytes(fram))
        self.power_cycle()

    def select_sweep(self, setup="FA014200000;MD02;"):
        # A CAT command sent while boot is settling can be lost. Verify
        # the setup before opening MODS, including on refusal paths.
        expected = setup.split(";")[0] + ";"
        for _ in range(3):
            self.cat(setup, wait_ms=200)
            if self.cat("FA;") == expected:
                break
        else:
            self.fail(f"Could not establish {setup}")
        self.highlight_mod(b"SWEEP")
        self.assert_ram(BUS, bytes(1))

    def start(self, *, repeat=False):
        self.press("MULTI", settle_ms=1250 if repeat else 110)
        self.assert_ram(PHASE, bytes([1]))
        self.assert_ram(BUS, bytes(1))
        self.release("MULTI", settle_ms=1)

    def gate(self):
        return bool(self.sim.main_io_shadow(0xFFFBA4) & 4)

    def hz(self):
        return int.from_bytes(self.ram(TX, 4))

    def stopped(self):
        self.advance(450)
        self.assert_ram(TOKEN, bytes(8))
        self.assert_ram(TRACE, bytes(64))
        self.assert_ram(BUS, bytes(1))
        self.assert_ram(SEQ, bytes(1))
        self.assertFalse(self.gate())
        self.assertEqual(self.hz(), 14_200_000)
        self.assert_wdt_healthy()

    def operating_state(self):
        status = self.sim.status()
        dsp = self.dsp()
        self.assertFalse(status.tx_led or dsp.tx_active or status.atas_motor_dir)
        return (
            self.ram(0xFF20CA, 180),  # active mode and VFO settings
            self.ram(0xFF2372, 8),  # both VFOs
            self.ram(0xFF20B8, 6),  # offset and active frequency
            self.ram(0xFF8CD3),  # split
            self.ram(0xFF8D1F),  # meter selection
            self.ram(0xFF8DCC, 6),  # power settings
            dsp.rx_mode,
            # Command 0x51 caches the last TX, not the current RX mode.
            # Check the next ordinary PTT separately after dismissal.
            dsp.width_code,
            dsp.rx_if_shift,
            dsp.tx_if_shift,
            status.fc50_cmd_count,
        )

    def sweep(self, center, mode):
        self.select_sweep(f"FA{center:09d};MD0{mode};PC050;")
        original = self.operating_state()
        self.start()
        writes = self.sim.status().fram_write_count
        before = self.sim.fram_bytes()
        low = ((center + 500) // 1000) * 1000 - 100_000
        points, durations = [], []
        last = self.hz()
        on = None
        for ms in range(0, 12_000, 5):
            self.advance(5)
            hz = self.hz()
            gate = self.gate()
            if hz != last:
                self.assertIsNone(on)
                self.assertFalse(gate)
                self.assert_ram(SEQ, bytes(1))
                self.assert_ram(BUS, bytes(1))
                last = hz
            if gate:
                self.assert_ram(BUS, bytes([7]))
                if on is None:
                    on = ms
                    points.append(hz)
                    # Two explicit gaps and a dip, supplied only after key-up.
                    i = len(points) - 1
                    self.set_meters(
                        fwd_power=0 if i == 5 else 100,
                        rev_power=0 if i == 30 else 8 + abs(i - 17),
                        settle_ms=0,
                    )
                if ms - on >= 55:
                    self.assert_ram(0xFF2401, bytes([0x20]))
                    self.assert_ram(0xFF2403, bytes([0x20]))
            elif on is not None:
                durations.append(ms - on)
                on = None
            if self.ram(PHASE, 1) == bytes([8]):
                break
        self.assertEqual(points, list(range(low, low + 200001, 5000)))
        self.assertEqual(len(durations), 41)
        self.assertTrue(all(65 <= t <= 100 for t in durations), durations)
        self.assert_ram(PHASE, bytes([8]))
        self.assertEqual(self.hz(), center)
        self.advance(350)
        self.assertEqual(self.operating_state(), original)
        self.assertEqual(self.sim.status().fram_write_count, writes)
        self.assertEqual(self.sim.fram_bytes(), before)
        self.assertEqual(self.panel_ram(GRID + 2, 5), b"SPLT1")
        self.assertEqual(int.from_bytes(self.panel_ram(GRID + 63, 2)), low // 1000)
        trace = self.panel_ram(GRID + 65, 44)
        self.assertEqual(trace[41:], bytes([41, 20, 0]))
        self.assertEqual([i for i, v in enumerate(trace[:41]) if not v], [5, 30])
        self.assertEqual(trace[17], 12)
        self.assertGreater(trace[0], trace[17])
        self.assertGreater(trace[40], trace[17])
        prior = self.lcd()
        self.turn_multi(1)
        self.advance(250)
        self.assertEqual(self.panel_ram(GRID + 65 + 42), bytes([21]))
        self.assertNotEqual(prior, self.lcd())
        self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 3, 4), b"MODS")
        self.assert_ram(TOKEN, bytes(8))
        self.assertFalse(self.gate())
        self.tap("F")
        self.ptt(True, settle_ms=230)
        self.assertTrue(self.dsp().tx_active)
        self.assertEqual(self.dsp().tx_mode, original[6])
        self.assertEqual(self.hz(), center)
        self.ptt(False)
        self.assert_wdt_healthy()


class AutomaticScan(ScanStack):
    def test_20m_scan(self):
        self.sweep(14_200_370, 2)

    def test_repeat_replaces_points_left_to_right_and_freezes(self):
        self.select_sweep()
        self.start(repeat=True)
        home = 14_200_000
        points = []
        was_on = False
        rests = 0
        seen_refresh = False
        for _ in range(3900):
            self.advance(10)
            gate = self.gate()
            if gate and not was_on:
                lap, slot = divmod(len(points), 41)
                points.append(self.hz())
                self.set_meters(
                    fwd_power=100,
                    rev_power=(20, 10, 15)[lap] if slot else (20, 0, 15)[lap],
                    settle_ms=0,
                )
            was_on = gate
            if self.ram(PHASE) == b"\x0a":
                self.assertEqual(self.hz(), home)
                self.assertFalse(gate)
                self.assert_ram(BUS, bytes(1))
                rests = max(rests, len(points) // 41)
            if 44 <= len(points) <= 48 and self.panel_ram(GRID + 2) == b"U":
                record = self.panel_ram(GRID + 65, 44)
                self.assertEqual(record[0], 0)  # gap replaces the old reading
                self.assertEqual(record[1], 13)
                self.assertEqual(record[40], 15)  # unvisited tail still visible
                self.assertIn(record[42], range(1, 8))
                seen_refresh = True
            if self.ram(PHASE) == b"\x08":
                break
        self.assertTrue(seen_refresh)
        self.assertEqual(rests, 2)
        self.assertEqual(points, list(range(home - 100_000, home + 100_001, 5000)) * 3)
        self.advance(350)
        self.assertEqual(self.panel_ram(GRID + 2, 5), b"SPLT1")
        self.assertEqual(self.panel_ram(GRID + 65, 41), bytes([14]) * 41)
        self.assertEqual(self.hz(), home)
        self.assert_ram(TOKEN, bytes(4))
        self.assert_ram(TRACE, bytes(64))
        self.assert_ram(0xFF909A, b"\x01")  # free, no display timeout
        self.assertFalse(self.gate())
        self.tap("F")
        self.stopped()

    def test_pause_inspect_restart_and_exit(self):
        self.select_sweep()
        self.start(repeat=True)
        self.set_meters(fwd_power=100, rev_power=20, settle_ms=1200)
        self.assertEqual(self.panel_ram(GRID + 2, 5), b"UPLT1")
        self.tap("MULTI")
        self.advance(350)
        self.assertEqual(self.hz(), 14_200_000)
        self.assert_ram(PHASE, b"\x08")
        self.assert_ram(TOKEN, bytes(4))
        self.assert_ram(BUS, bytes(1))
        self.assertFalse(self.gate())
        frozen = self.panel_ram(GRID + 65, 44)
        self.assertEqual(frozen[0], 15)
        self.assertEqual(frozen[40], 0)
        self.turn_multi(-1)
        self.advance(300)
        self.assertEqual(self.panel_ram(GRID + 65 + 42), b"\x13")
        self.start()
        self.advance(500)
        self.assertEqual(self.panel_ram(GRID + 2, 5), b"TPLT1")
        self.tap("MULTI")
        self.advance(350)
        self.assert_ram(PHASE, b"\x08")
        self.start(repeat=True)
        self.advance(500)
        self.assertEqual(self.panel_ram(GRID + 2, 5), b"UPLT1")
        self.tap("F")
        self.stopped()

    def test_overlong_hold_cancelled(self):
        self.select_sweep()
        self.long_hold("MULTI", hold_ms=2450)
        self.stopped()

    def test_cancel_does_not_advance(self):
        self.select_sweep()
        self.start()
        for phase in (2, 3, 4, 5, 6):
            self.wait_until(
                lambda: self.ram(PHASE, 1) == bytes([phase]), poll_ms=2, timeout_ms=300
            )
            saved = self.sim.snapshot()
            for action in ("CLAR", "MULTI", "F", "turn", "mic", "data"):
                with self.subTest(phase=phase, action=action):
                    self.sim.restore(saved)
                    if action in ("data", "mic"):
                        data = action == "data"
                        self.ptt(True, data=data, settle_ms=350)
                        self.assertFalse(self.ram(BUS, 1)[0] & 1)
                        self.assertEqual(self.hz(), 14_100_000)
                        self.ptt(False, data=data)
                    elif action == "turn":
                        self.turn_multi(1)
                    else:
                        self.tap(action)
                    if action == "MULTI":
                        self.advance(250)
                        self.assert_ram(PHASE, b"\x08")
                        self.tap("F")
                    self.stopped()
            self.sim.restore(saved)

    def test_faults_with_carrier(self):
        self.select_sweep()
        self.start()
        self.wait_until(lambda: self.ram(PHASE) == b"\x04", poll_ms=2)
        saved = self.sim.snapshot()
        # Locate MAIN RAM in the simulator snapshot, never write the radio.
        prefix = self.ram(0xFF2000, 64)
        self.assertEqual(saved.count(prefix), 1)
        base = saved.index(prefix) - 0xFF2000
        for addr, value in (
            (0xFF9091, b"\x07"),  # lifecycle cancellation
            (0xFF9098, b"\x00\x01"),  # lease expiry
            (TRACE + 58, b"\x00\x01"),  # scan deadline
            (0xFF202F, b"\x00"),  # lost PANEL ready
        ):
            with self.subTest(addr=hex(addr)):
                fault = bytearray(saved)
                fault[base + addr : base + addr + len(value)] = value
                self.sim.restore(bytes(fault))
                self.stopped()
        self.sim.restore(saved)
        self.set_meters(fwd_power=100, rev_power=60, settle_ms=0)
        self.stopped()

    def test_refuse_erased_scale(self):
        self.cold_boot_erased_fram()
        self.select_sweep()
        self.long_hold("MULTI")
        self.stopped()

    def test_no_restart_after_reset(self):
        self.select_sweep()
        self.start()
        self.wait_until(self.gate, poll_ms=5)
        self.power_cycle()
        self.stopped()

    def test_refuse_ineligible_setup(self):
        for setup in (
            "FA014050000;MD02;",
            "FA014300000;MD02;",
            "FA014200000;MD04;",
            "FA014200000;MD02;ST1;",
        ):
            with self.subTest(setup=setup):
                self.select_sweep(setup)
                self.long_hold("MULTI", settle_ms=40)
                self.assert_ram(TOKEN, bytes(8))
                self.assert_ram(BUS, bytes(1))
                self.assertFalse(self.gate())


class MixedScan(ScanStack):
    patches = (*BASE, "quick-tune", "profiles", "dual-tx-meter", "atas-tune")

    def test_40m_scan(self):
        self.sweep(7_150_000, 1)

    def test_quick_tune_still_owns_its_request(self):
        self.cat("FA014200000;MD02;")
        self.start_quick_tune()
        self.assert_ram(BUS, b"\x03")
        self.assertTrue(self.gate())
        self.tap("CLAR")
        self.stopped()


class UnextendedBus(ScanStack):
    point_extension = False

    def test_published_bus_cannot_start_scan(self):
        self.select_sweep()
        self.long_hold("MULTI")
        self.stopped()


class StackedScan(ScanStack):
    upstream_patches = UPSTREAM_RECOMMENDED
    patches = (
        *MixedScan.patches,
        "menu-favorites",
        "idle-multi",
        "band-filters",
        "softkey-pages",
        "data-wide-default",
        "swr-plot",
    )

    def test_full_stack(self):
        self.sweep(14_200_000, 2)

    def test_busy_lease_preserved(self):
        self.cat("FA014200000;MD02;")
        self.highlight_mod(b"PLOT ")
        self.tap("MULTI")
        self.tap("MULTI")
        token = self.ram(0xFF9094, 4)
        self.assertEqual(token[-1], 4)
        payload = self.ram(TRACE, 52)
        self.select_sweep()
        self.long_hold("MULTI")
        self.assert_ram(TOKEN, bytes(8))
        self.assert_ram(BUS, bytes(1))
        self.assert_ram(0xFF9094, token)
        self.assert_ram(TRACE, payload)
        self.assertFalse(self.gate())
