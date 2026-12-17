"""Per-VFO sideband through the front panel, CAT and stock band records."""

from tools.acceptance import RadioTestCase

GRID = 0xFF2A19  # PANEL's received popup, not MAIN's outgoing buffer
BFO = 0xFF8D6C
MODE = 0xFF8CF8
TIMER = 0xFF23D4


class SelectTests(RadioTestCase):
    patches = ("key-bus", "mode-select")

    def mode(self, cursor=0):
        self.long_hold("BAND")
        self.assertEqual(
            self.panel_ram(GRID, 14), bytes([cursor, 7, 0]) + b"MODE SELECT"
        )

    def side(self, cursor=1):
        # PANEL marks the selected cell's length byte for reverse video.
        cells = bytearray(b"\x03LSB  \x04AUTO \x03USB  ")
        cells[6 * cursor] |= 0x80
        self.assertEqual(
            self.panel_ram(GRID, 37),
            bytes([cursor, 10, 0]) + b"SSB SIDEBAND    " + cells,
        )

    def expect_ssb(self, effective, *, setting=2):
        self.assert_on_operating_screen()
        self.assert_ram(BFO, bytes([0x0C | setting]))  # retain DATA and RTTY
        self.assert_fram(0x1EC, bytes([0x0C | setting]))
        # Only a fixed global override can disagree with the stored mode.
        if setting == 2:
            self.assert_cat("MD0;", f"MD0{effective + 1};")
            self.assertEqual(self.ram(0xFF2070)[0] & 15, effective)
            self.assertEqual(self.ram(0xFF2071)[0] >> 7, effective)
        self.assertEqual(self.dsp().rx_mode_name, ("LSB", "USB")[effective])
        self.assertEqual(self.operating_payload(board="panel")[1], effective)
        self.assert_wdt_healthy()

    def pick(self, step, *, from_cw=False):
        self.mode(int(from_cw))
        if from_cw:
            self.turn_multi(-1)
        self.tap("MULTI")
        self.side()
        if step:
            self.turn_multi(step)
            self.side(1 + step)
        self.tap("MULTI")

    def test_picker_isolated_across_bands_vfos_and_restart(self):
        self.pick(1)
        self.expect_ssb(1)
        self.cat("BS01;")
        self.assert_cat("FA;", "FA003500000;")
        self.expect_ssb(0)
        self.cat("BS03;")
        self.assert_cat("FA;", "FA007000000;")
        for restart in (False, True):
            if restart:
                self.power_cycle()
            self.expect_ssb(1)
            self.tap("AB")
            self.expect_ssb(0)
            self.tap("AB")
            self.expect_ssb(1)
        self.pick(0)
        self.expect_ssb(0)

    def test_cat_sideband_drives_synth_and_survives_band_recall(self):
        for band, standard in ((3, 0), (5, 1)):
            self.cat(f"BS0{band};")
            self.expect_ssb(standard)
            # Same frequency, different last-written first LO reference word.
            frequency = self.cat("FA;")
            lo = self.ram(0xFF2340, 4)
            self.cat(f"MD0{2 - standard};")
            self.expect_ssb(1 - standard)
            self.assert_cat("FA;", frequency)
            self.assertNotEqual(self.ram(0xFF2340, 4), lo)
        self.power_cycle()
        self.expect_ssb(0)
        self.cat("BS03;")
        self.expect_ssb(1)
        self.cat("BS05;")
        self.expect_ssb(0)
        self.pick(0)
        self.expect_ssb(1)

    def test_only_explicit_auto_reselects_at_frequency_boundaries(self):
        for hz, standard in ((5000000, 1), (5500000, 0), (10000000, 1)):
            self.cat(f"FA{hz - 10:09d};")
            self.turn_vfo(12)
            self.assertGreater(int(self.cat("FA;")[2:-1]), hz)
            self.expect_ssb(1 - standard)
            self.cat(f"FA{hz:09d};")
            self.pick(0)
            self.expect_ssb(standard)

    def test_fixed_bfo_is_global_until_picker_commit(self):
        for fixed in (0, 1):
            self.cat(f"EX1107{fixed};")
            for band in (5, 3):
                self.cat(f"BS0{band};")
                self.expect_ssb(1 - fixed, setting=fixed)
            self.pick(1 if fixed else -1)
            self.expect_ssb(fixed)
        self.cat("EX11070;")
        self.pick(0)
        self.expect_ssb(0)

    def test_pitch_and_direct_flips(self):
        # 07-11 CW FREQ DISPLAY: DIRECT or OFFSET (factory 700 Hz pitch).
        for offset in (0, 1):
            self.cat(f"EX0711{offset};")
            self.assert_cat("EX0711;", f"EX0711{offset};")
            for band, hz, standard in ((3, 7100000, 0), (5, 14200000, 1)):
                self.cat(f"BS0{band};")
                self.cat(f"FA{hz:09d};")
                for step in (-1, 1, -1):
                    self.pick(step)
                    self.expect_ssb(int(step > 0))
                    self.assert_cat("FA;", f"FA{hz:09d};")
                cw = hz + offset * (700 if standard else -700)
                self.cat("MD03;")
                for step, side in ((1, 1), (-1, 0), (0, standard)):
                    with self.subTest(offset=offset, band=band, step=step):
                        self.assert_cat("FA;", f"FA{cw:09d};")
                        self.pick(step, from_cw=True)
                        self.expect_ssb(side)
                        self.assert_cat("FA;", f"FA{hz:09d};")
                        self.cat("MD03;")
                        self.assert_cat("FA;", f"FA{cw:09d};")
                self.cat("MD02;")

    def test_unwind_forced_bfo_before_restoring_auto(self):
        self.cat("EX11070;MD03;")
        self.assert_cat("FA;", "FA007000700;")
        self.pick(-1, from_cw=True)
        self.expect_ssb(0)
        self.assert_cat("FA;", "FA007000000;")

    def test_qmb_and_memory_skip_sideband_picker(self):
        self.cat("MD02;")
        self.long_hold("QMB")
        self.tap("QMB")
        self.assertTrue(self.ram(0xFF8CE4)[0] & 1)
        self.mode()
        self.tap("MULTI")
        self.expect_ssb(1)
        self.tap("VM")
        self.assertTrue(self.ram(0xFF8CD0)[0] & 0x7E)
        self.mode()
        self.tap("MULTI")
        self.assert_on_operating_screen()
        self.assert_ram(BFO, b"\x0e")

    def test_click_twice_and_abandon_on_usb(self):
        self.mode()
        self.tap("MULTI")
        self.side()
        auto = self.lcd()
        self.turn_multi(1)
        self.side(2)
        self.assertNotEqual(auto, self.lcd())
        self.assert_ram(BFO, b"\x0e")
        self.tap("MULTI")
        self.expect_ssb(1)
        self.power_cycle()
        self.expect_ssb(1)
        self.mode()
        self.advance(2200)
        self.assertTrue(self.ram(0xFF2031)[0] & 0x20)
        self.advance(650)
        self.expect_ssb(1)
        self.mode()
        self.tap("MULTI", hold_ms=80, settle_ms=100)
        self.side()
        self.assert_ram(BFO, b"\x0e")
        self.tap("MULTI", hold_ms=80)
        self.expect_ssb(0)

    def test_vfo_only_cw_to_ssb_timers_and_no_early_application(self):
        self.mode()
        self.turn_vfo(80, step_ms=10)
        self.assert_ram(MODE, b"\x01")
        self.advance(600)
        self.assert_cat("MD0;", "MD03;")
        self.mode(1)
        self.turn_vfo(-80, step_ms=10)
        self.assert_ram(MODE, b"\0")
        self.assertIn(int.from_bytes(self.ram(TIMER, 2)), range(30, 45))
        self.advance(620)
        self.side()
        self.assertIn(int.from_bytes(self.ram(TIMER, 2)), range(260, 290))
        self.assert_cat("MD0;", "MD03;")
        self.turn_vfo(80, step_ms=10)
        self.side(2)
        self.assert_ram(BFO, b"\x0e")
        self.advance(600)
        self.expect_ssb(1)
        self.assert_cat("FA;", "FA007000000;")

    def test_mixed_knobs_held_click_and_untouched_sideband_timeout(self):
        self.mode()
        self.turn_multi(1)
        self.tap("MULTI")
        self.assert_cat("MD0;", "MD03;")
        self.mode(1)
        self.turn_multi(-1)
        self.long_hold("MULTI", hold_ms=1100, settle_ms=80)
        self.side()
        self.turn_vfo(-80, step_ms=10)
        self.side(0)
        self.turn_multi(-1)
        self.side(2)
        self.turn_multi(1)
        self.side(0)
        self.tap("MULTI")
        self.expect_ssb(0)
        self.cat("EX11070;")
        self.mode()
        self.turn_multi(1)
        self.turn_multi(-1)
        self.advance(800)
        self.side()
        self.assert_ram(BFO, b"\x0c")
        self.advance(3100)
        self.expect_ssb(1, setting=0)
        self.assert_cat("MD0;", "MD01;")

    def test_interruptions_do_not_commit(self):
        for key in ("F", "PTT"):
            self.mode()
            self.tap("MULTI")
            self.turn_multi(1)
            self.side(2)
            if key == "PTT":
                self.ptt()
                self.ptt(False)
            else:
                self.tap(key)
            self.advance(1800)
            self.expect_ssb(0)

    def test_band_picker_and_non_ssb_confirmation(self):
        self.tap("BAND")
        self.assertEqual(self.panel_ram(GRID + 3, 11), b"BAND SELECT")
        self.turn_multi(1)
        self.assert_ram(MODE + 1, b"\x04")
        self.tap("MULTI")
        self.assert_on_operating_screen()
        self.assertNotEqual(self.cat("FA;"), "FA007000000;")
        self.tap("BAND")
        self.turn_multi(-1)
        self.advance(550)
        self.assert_cat("FA;", "FA007000000;")
        self.mode()
        self.turn_multi(-2)
        self.assert_ram(MODE, b"\x04")
        self.tap("MULTI")
        self.assert_on_operating_screen()
        self.assert_cat("MD0;", "MD0D;")  # AM-N on the factory fixture
        self.assert_wdt_healthy()
