"""Front-panel controls, stock PANEL grid and effective SSB on 40 m."""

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
            bytes([cursor, 10, 0]) + b"SSB BFO   GLOBAL" + cells,
        )

    def expect_ssb(self, setting, effective):
        self.assert_on_operating_screen()
        self.assert_ram(BFO, bytes([0x0C | setting]))  # retain DATA and RTTY
        self.assert_fram(0x1EC, bytes([0x0C | setting]))
        # MD0 reports the underlying VFO mode, NOT effective SSB BFO.
        self.assertEqual(self.operating_payload(board="panel")[1], effective)
        self.assert_wdt_healthy()

    def test_click_twice_and_abandon_on_forced_usb(self):
        self.mode()
        self.tap("MULTI")
        self.side()
        auto = self.lcd()
        self.turn_multi(1)
        self.side(2)
        self.assertNotEqual(auto, self.lcd())
        self.assert_ram(BFO, b"\x0e")
        self.tap("MULTI")
        self.expect_ssb(0, 1)
        self.power_cycle()
        self.expect_ssb(0, 1)
        self.mode()
        self.advance(2200)
        self.assertTrue(self.ram(0xFF2031)[0] & 0x20)
        self.advance(650)
        self.expect_ssb(0, 1)
        self.mode()
        self.tap("MULTI", hold_ms=80, settle_ms=100)
        self.side()
        self.assert_ram(BFO, b"\x0c")
        self.tap("MULTI", hold_ms=80)
        self.expect_ssb(2, 0)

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
        self.assertIn(int.from_bytes(self.ram(TIMER, 2)), range(110, 140))
        self.assert_cat("MD0;", "MD03;")
        self.turn_vfo(80, step_ms=10)
        self.side(2)
        self.assert_ram(BFO, b"\x0e")
        self.advance(600)
        self.expect_ssb(0, 1)
        self.assert_cat("FA;", "FA007000000;")

    def test_mixed_knobs_held_click_and_passive_auto(self):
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
        self.expect_ssb(1, 0)
        self.mode()
        self.turn_multi(1)
        self.turn_multi(-1)
        self.advance(800)
        self.side()
        self.assert_ram(BFO, b"\x0d")
        self.advance(1300)
        self.expect_ssb(2, 0)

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
            self.expect_ssb(2, 0)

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
