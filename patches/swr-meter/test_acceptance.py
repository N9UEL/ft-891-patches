"""The arithmetic provider alone must be unreachable from stock code."""

from tools.acceptance import RadioTestCase


class MeterIsolation(RadioTestCase):
    patches = ("swr-meter",)

    def test_only_erased_main_space_changes(self):
        main, panel = self._session.build_stack(self.patches)
        stock = self._session.stock_main
        start, end = 0x48600, 0x48668
        self.assertEqual(panel, self._session.stock_panel)
        self.assertEqual(stock[start:end], b"\xff" * (end - start))
        self.assertNotEqual(main[start:end], stock[start:end])
        self.assertEqual(main[:start], stock[:start])
        self.assertEqual(main[end:], stock[end:])
        self.assert_on_operating_screen()
        self.assertFalse(self.sim.status().tx_led)
        self.assertFalse(self.dsp().tx_active)
