"""Indicated SWR, using only simulator ADC inputs and synthetic calibration."""

from tools.acceptance import UPSTREAM_RECOMMENDED, RadioTestCase

BASE = ("display-bus", "badge-bus", "swr-meter", "swr-hold")
STATE = 0xFF8F44


class Hold(RadioTestCase):
    patches = BASE

    def prepare(self):
        # Set only the simulator's group 1..3 reverse scale to unity.
        fram = bytearray(self.sim.fram_bytes())
        fram[0xE3] = 128
        self.sim.load_fram(bytes(fram))
        self.power_cycle()
        self.advance(350)
        self.assert_ram(0xFF8C7B, b"\x80")
        self.cat("FA014200000;MD02;", wait_ms=400)
        self.assertEqual(self.cat("FA;MD0;"), "FA014200000;MD02;")

    def badges(self):
        return self.operating_payload(board="panel")[56:100]

    def test_peak_between_frames_then_lower_and_empty(self):
        self.prepare()
        for ms, mode in ((2, 0), (1, 1), (3, 2)):
            with self.subTest(mode=mode):
                self.cat(f"MS{ms};")
                self.set_meters(fwd_power=128, rev_power=13)
                self.ptt(True)
                self.assertEqual(self.operating_payload(board="panel")[12] & 7, mode)
                self.assert_ram(STATE, b"\x01\x0c")
                self.assertNotIn(b"SWR", self.badges())
                self.set_meters(fwd_power=128, rev_power=27, settle_ms=15)
                self.set_meters(fwd_power=128, rev_power=15)
                self.assert_ram(STATE, b"\x01\x0f")
                self.ptt(False)
                self.assertIn(b"\xc0SWR\xc01.5", self.badges())
        self.ptt(True)
        self.ptt(False)
        self.assertIn(b"\xc0SWR\xc01.2", self.badges())
        self.set_meters(fwd_power=9, rev_power=0)
        self.ptt(True)
        self.ptt(False)
        self.assertNotIn(b"SWR", self.badges())
        self.assert_wdt_healthy()

    def test_split_expiry_and_retune(self):
        self.prepare()
        self.assertEqual(self.cat("FB014210000;ST1;ST;"), "ST1;")
        self.set_meters(fwd_power=128, rev_power=0)
        self.ptt(True)
        self.ptt(False)
        self.assertIn(b"\xc0SWR\xc01.0", self.badges())
        self.assertIn(b"SPL", self.badges())
        self.advance(9600)
        self.assertIn(b"1.0", self.badges())
        self.advance(400)
        self.assertNotIn(b"SWR", self.badges())
        self.ptt(True)
        self.ptt(False)
        self.assertIn(b"1.0", self.badges())
        self.turn_vfo(2)
        self.assertNotIn(b"SWR", self.badges())
        self.assert_wdt_healthy()

    def test_warning_keeps_priority_without_wrapping_the_peak(self):
        self.prepare()
        self.set_meters(fwd_power=128, rev_power=128)
        self.ptt(True, settle_ms=500)
        self.assertTrue(self.ram(0xFF2013)[0] & 0x10)
        self.assertNotIn(b"\xc0SWR", self.badges())
        self.assert_ram(STATE, bytes((1, 99)))
        self.ptt(False, settle_ms=500)
        self.assertIn(b"\xc0SWR\xc09.9", self.badges())
        self.assert_wdt_healthy()

    def test_erased_scale_cannot_wrap_to_perfect_match(self):
        self.assert_ram(0xFF8C7B, b"\xff")
        self.set_meters(fwd_power=100, rev_power=129)
        self.ptt(True)
        self.assert_ram(0xFF243B, bytes((100, 129)))
        self.ptt(False)
        self.assertNotIn(b"SWR", self.badges())
        self.assert_ram(STATE, bytes(4))


class StackedHold(Hold):
    patches = (*BASE, "key-bus", "softkey-pages", "dual-tx-meter")
    upstream_patches = UPSTREAM_RECOMMENDED
