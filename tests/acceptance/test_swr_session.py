"""Exercise the synthetic SWEEP subscriber only in a dual-MCU simulator."""

import tempfile
from dataclasses import replace
from pathlib import Path

from tools.acceptance import RadioTestCase, _apply_region_checked
from tools.check_allocations import validate_allocations
from tools.patchbuild import ROOT, Place, Ptr, binutils_dir, link_target, read_spec

FIXTURE = Path(__file__).with_name("swr-session") / "fixture.toml"
GRID = 0xFF2A19
PRIVATE = 0xFF9058
TOKEN = 0xFF9094
PHASE = TOKEN + 6
RECORD = TOKEN + 8
SAMPLES = bytes(
    [
        28,
        27,
        25,
        23,
        21,
        20,
        19,
        18,
        16,
        16,
        15,
        14,
        13,
        13,
        13,
        13,
        12,
        13,
        13,
        13,
        13,
        13,
        14,
        14,
        14,
        15,
        16,
        16,
        17,
        18,
        19,
        20,
        20,
        22,
        23,
        24,
        25,
        26,
        28,
        29,
        30,
    ]
)


class SessionStack(RadioTestCase):
    busy = False
    patches = (
        "key-bus",
        "lifecycle-bus",
        "scratch-bus",
        "function-pages",
        "swr-replay",
    )

    @classmethod
    def stack_snapshot(cls, session):
        validate_allocations([*(ROOT / "patches").glob("*/patch.toml"), FIXTURE])
        main, panel = session.build_stack(cls.patches)
        images = {"main": bytearray(main), "panel": bytearray(panel)}
        masks = {k: bytearray(len(v)) for k, v in images.items()}
        spec = read_spec(FIXTURE)
        with tempfile.TemporaryDirectory() as tmp:

            def add(target, root, name, board="main"):
                for region in link_target(
                    target, root, binutils_dir(), None, Path(tmp) / name
                ):
                    _apply_region_checked(
                        images[board], masks[board], region, board=board, owner=name
                    )

            add(spec.targets["main"], spec.root, "SWEEP")
            add(spec.targets["panel"], spec.root, "display", "panel")
            if cls.busy:
                # Reuse the scratch supervisor's slot 1 sentinel owner.
                root = ROOT / "patches/scratch-bus"
                probe = replace(
                    read_spec(root / "patch.toml").targets["main"],
                    places=(Place(0x48800, ("probe.s",), (), "erased", None),),
                    ptrs=(Ptr(0x48204, "_probe", "erased"),),
                )
                add(probe, root, "probe")
        # Give the test subscriber first refusal on turns. Both handlers
        # were linked into independently checked, otherwise erased slots.
        image = images["main"]
        image[0x402C0:0x402C8] = image[0x402C4:0x402C8] + image[0x402C0:0x402C4]
        return session.snapshot_images(bytes(image), bytes(images["panel"]))[0]

    def open_page(self):
        for _ in range(4):
            self.tap("F")
        self.assertEqual(self.panel_ram(GRID + 19, 6), b"\x05SWEEP")


class BusyWorkspace(SessionStack):
    busy = True

    def test_refuse_foreign_lease(self):
        self.open_page()
        for _ in range(2):
            self.tap("MULTI")
            self.assert_ram(PRIVATE, bytes(5))
            self.assert_ram(TOKEN, (0x301).to_bytes(4))
            self.assert_ram(PHASE, b"\x02")
            self.assert_ram(RECORD, b"\xa5" * 96)


class ReplaySession(SessionStack):
    def assert_idle(self):
        self.assert_ram(PRIVATE, bytes(5))
        self.assert_ram(PHASE, b"\x01")
        self.assert_ram(RECORD, bytes(96))

    def open_page(self):
        super().open_page()
        self.assert_idle()

    def assert_running(self):
        self.assert_ram(PHASE, b"\x02")
        self.assert_ram(PRIVATE, self.ram(TOKEN, 4))
        record = self.ram(RECORD, 44)
        count = record[41]
        self.assertGreater(count, 0)
        self.assertLess(count, 41)
        self.assertEqual(
            record, SAMPLES[:count].ljust(41, b"\0") + bytes([count, 255, 1])
        )

    def operating_state(self):
        status = self.sim.status()
        dsp = self.dsp()
        self.assertFalse(status.tx_led or dsp.tx_active or status.atas_motor_dir)
        return (
            self.ram(0xFF2372, 8),  # both VFOs
            self.ram(0xFF20B8, 6),  # clarifier offset and active frequency
            self.ram(0xFF8CD3),  # split
            self.ram(0xFF8D1F),  # meter selection
            self.ram(0xFF8DCC, 6),  # HF and 50 MHz power settings
            dsp.rx_mode,
            dsp.tx_mode,
            dsp.width_code,
            dsp.rx_if_shift,
            dsp.tx_if_shift,
            status.fc50_cmd_count,
            status.fram_write_count,
            self.sim.fram_bytes(),
        )

    def test_hold_once_complete_and_dismiss(self):
        self.open_page()
        page = self.lcd()
        before = self.operating_state()
        self.long_hold("MULTI")
        self.assert_running()
        self.assertEqual(self.panel_ram(GRID + 3, 4), b"SIM1")
        self.assertTrue(0 < self.panel_ram(GRID + 65 + 41)[0] < 41)
        self.assertEqual(before, self.operating_state())
        self.advance(2500)
        self.assert_ram(RECORD, SAMPLES + bytes([41, 30, 1]))
        self.advance(500)
        self.assertEqual(self.panel_ram(GRID + 65, 44), SAMPLES + bytes([41, 30, 1]))
        original = self.lcd()
        # Same page-order pixels as the direct-call PANEL renderer.
        self.assertEqual(original[2], 185)  # inverted S in SIM
        self.assertEqual(original[160 + 119], 46)  # cursor
        self.assertEqual(original[4 * 160 + 70], 112)  # minimum
        self.turn_multi(1)
        self.assertEqual(self.panel_ram(GRID + 65, 44), SAMPLES + bytes([41, 31, 1]))
        self.assertEqual(self.lcd()[4 * 160 + 70], 112)
        self.assertEqual(before, self.operating_state())
        self.assertNotEqual(self.lcd(), original)
        self.turn_multi(-1)
        self.assertEqual(self.lcd(), original)
        self.tap("MULTI")
        self.assert_idle()
        self.assertEqual(self.lcd(), page)
        self.assertEqual(before, self.operating_state())
        self.long_hold("F")
        self.assert_on_operating_screen()
        self.assert_softkey(1, "SCP")
        self.tap("B")
        self.advance(500)
        self.assertTrue(self.ram(0xFF202B)[0] & 2)  # stock scope opens

    def test_competing_inputs_discard_progress(self):
        self.open_page()
        page = self.lcd()
        before = self.operating_state()
        for action in (lambda: self.turn_multi(1), lambda: self.tap("A")):
            self.tap("MULTI")
            self.assert_running()
            action()
            self.advance(350)
            self.assert_idle()
            self.assertEqual(self.lcd(), page)
            self.assertEqual(self.operating_state(), before)

    def test_cancel_and_expire(self):
        self.open_page()
        self.tap("MULTI")
        self.assert_running()
        self.tap("MULTI")
        self.assert_idle()
        self.tap("MULTI")
        self.assert_running()
        self.assert_ram(TOKEN, bytes([0, 0, 2, 3]))
        self.advance(8200)
        self.assert_idle()
        self.assert_ram(PHASE + 1, b"\xff")
        self.assertEqual(self.panel_ram(GRID + 3, 4), b"MODS")

    def test_leave_grid_and_restart(self):
        self.open_page()
        self.tap("MULTI")
        self.assert_running()
        self.tap("F")
        self.assert_idle()
        self.assertEqual(self.panel_ram(GRID + 3, 10), b"FUNCTION-1")
        for _ in range(3):
            self.tap("F")
        self.assert_idle()
        self.tap("MULTI")
        self.assert_running()
        self.power_cycle()
        self.assert_idle()
        self.assert_on_operating_screen()
