"""RadioSim baselines for #101. These are not SWEEP release criteria."""

import tempfile
from dataclasses import replace
from pathlib import Path

from tools.acceptance import UPSTREAM_RECOMMENDED, RadioTestCase, _apply_region_checked
from tools.check_allocations import validate_allocations
from tools.patchbuild import ROOT, binutils_dir, link_target, read_spec

FIXTURE = Path(__file__).with_name("swr-stop") / "fixture.toml"
PHASE = 0xFF905E
PHDR = 0xFFFBA4
QT_ACTIVE = 0xFF9034


class StockPowerFloor(RadioTestCase):
    def test_cw_below_five_watts_rejected_not_clamped(self):
        # All six power menus, three region columns, min/max pairs.
        limits = self._session.stock_main[0xC968:0xC98C]
        self.assertEqual(set(limits[::2]), {5})
        for frequency in (14_200_000, 50_150_000):
            with self.subTest(frequency=frequency):
                self.cat(f"MD03;FA{frequency:09d};PC010;")
                self.assertEqual(
                    self.cat("FA;MD0;PC;"), f"FA{frequency:09d};MD03;PC010;"
                )
                for value in (1, 4):
                    self.assertEqual(self.cat(f"PC{value:03d};"), "?;")
                    self.assertEqual(self.cat("PC;"), "PC010;")
                self.assertEqual(self.cat("PC005;PC;"), "PC005;")
                self.assertFalse(self.sim.main_io_shadow(PHDR) & 4)


class StopProbe(RadioTestCase):
    patches = (
        "key-bus",
        "lifecycle-bus",
        "scratch-bus",
        "function-pages",
        "quick-tune",
    )
    stall_ms = 0

    @classmethod
    def stack_snapshot(cls, session):
        validate_allocations([*(ROOT / "patches").glob("*/patch.toml"), FIXTURE])
        main, panel = session.build_stack(cls.patches, cls.upstream_patches)
        image, written = bytearray(main), bytearray(len(main))
        spec = read_spec(FIXTURE)
        target = spec.targets["main"]
        target = replace(target, symbols={**target.symbols, "stall_ms": cls.stall_ms})
        with tempfile.TemporaryDirectory() as tmp:
            for region in link_target(
                target, spec.root, binutils_dir(), None, Path(tmp) / "probe"
            ):
                _apply_region_checked(
                    image, written, region, board="main", owner="observer"
                )
        return session.snapshot_images(bytes(image), panel)[0]

    def start_probe(self):
        self.cat("FA014200000;MD02;")
        self.highlight_mod(b"QTUNE")
        self.assert_ram(PHASE, b"\0")
        self.assertFalse(self.sim.main_io_shadow(PHDR) & 4)
        self.press("MULTI", settle_ms=0)
        self.wait_until(lambda: self.ram(PHASE)[0], timeout_ms=300, poll_ms=1)
        self.assertTrue(self.sim.main_io_shadow(PHDR) & 4)

    def check_cleanup(self):
        self.wait_until(lambda: self.ram(PHASE) == b"\x03", timeout_ms=50, poll_ms=1)
        # Allow two more nominal ticks. CLEANUP is not an RF-off acknowledgement.
        self.advance(20)
        self.assert_ram(QT_ACTIVE, b"\x03")
        self.assertTrue(self.sim.main_io_shadow(PHDR) & 4)
        self.release("MULTI")
        self.tap("CLAR")
        self.assert_ram(QT_ACTIVE, b"\0")
        self.assertFalse(self.sim.main_io_shadow(PHDR) & 4)
        self.assertFalse(self.dsp().tx_active)
        self.assert_wdt_healthy()


class ForegroundCancel(StopProbe):
    def test_dispatch_does_not_own_the_carrier(self):
        self.start_probe()
        self.check_cleanup()


class StalledForeground(StopProbe):
    stall_ms = 120

    def test_watchdog_does_not_bound_a_hundred_ms_point(self):
        # Use the clock divider and counter programmed by stock MAIN rather
        # than the acceptance harness's shorter wall-time override.
        self.sim.set_wdt_timeout(main_ms=0, panel_ms=self._session.wdt_timeout_ms)
        self.start_probe()
        before = self.sim.status()
        self.assertTrue(before.main_wdt_enabled)
        self.assert_ram(0xFF9091, b"\x07")  # pending global cancellation
        for _ in range(105):
            self.advance(1)
            self.assert_ram(PHASE, b"\x01")
            self.assertTrue(self.sim.main_io_shadow(PHDR) & 4)
        after = self.sim.status()
        self.assertEqual(after.sim_ms - before.sim_ms, 105)
        self.assertGreater(after.panel_wdt_kicks, before.panel_wdt_kicks)
        self.assertEqual(after.main_wdt_kicks, before.main_wdt_kicks)
        self.assertEqual(after.main_wdt_overflows, 0)
        self.assert_ram(0xFF9091, b"\x07")
        self.check_cleanup()


class StackedStop(StalledForeground):
    upstream_patches = UPSTREAM_RECOMMENDED
    patches = (
        *StopProbe.patches,
        "menu-favorites",
        "idle-multi",
        "dual-tx-meter",
        "band-filters",
        "softkey-pages",
        "profiles",
        "data-wide-default",
    )
