"""No subscribers: compare the installed loop wrapper against stock."""

from tools.acceptance import RadioTestCase


class EmptyLifecycleBus(RadioTestCase):
    patches = ("lifecycle-bus",)

    def test_normal_loop_only_and_no_ui_changes(self):
        session = self._session
        patched, panel = session.build_stack(self.patches)
        self.assertEqual(panel, session.stock_panel)
        # Compare the displaced JSR by target, without embedding vendor bytes.
        stock = session.stock_main
        self.assertEqual(stock[0x15BA], 0x5E)
        self.assertEqual(int.from_bytes(stock[0x15BB:0x15BE]), 0x2A86C)
        self.assertEqual(patched[:0x15BA], stock[:0x15BA])
        self.assertEqual(patched[0x15BE:0x48220], stock[0x15BE:0x48220])
        self.assert_ram(0xFF9090, b"\x01\x00")

        def exercise():
            self.assert_on_operating_screen()
            yield self.lcd()
            self.tap("F")
            self.assert_in_flist()
            self.turn_multi(1)
            yield self.lcd()
            self.power_cycle()
            self.assert_on_operating_screen()
            yield self.lcd()
            yield self.sim.fram_bytes()

        observed = list(exercise())
        self.assert_ram(0xFF9090, b"\x01\x00")
        self.sim.restore(session.boot_snapshot((), ())[0])
        session._arm_wdt(self.sim)
        self.assertEqual(observed, list(exercise()))
