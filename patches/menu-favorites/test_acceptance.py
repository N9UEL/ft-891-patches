"""Acceptance tests for patches/menu-favorites on the full dual-MCU simulator."""

from __future__ import annotations

from tools.acceptance import OP_OFF_TOAST_CENTER, EmbeddedMainStack, RadioTestCase

FRAM_FAV_BASE = 0x5800


class LivePower:
    def assert_power(self, title, watts):
        self.assert_on_operating_screen()
        self.assert_toast(title, board="panel")
        pos = OP_OFF_TOAST_CENTER
        payload = self.operating_payload(board="panel")
        self.assertEqual(
            payload[pos : pos + 28], f"{title:14}{str(watts) + 'W':14}".encode()
        )
        self.assert_ram(0xFF8DCC if title == "HF SSB PWR" else 0xFF8DCE, bytes([watts]))

    def test_release_turn_dismiss_and_restore_cursor(self):
        cursor = self.ram(0xFF8CD6, 2)
        favorites = self.fram(FRAM_FAV_BASE, 4)
        self.chord("F", "B")
        self.assert_power("HF SSB PWR", 50)
        self.assert_fram(FRAM_FAV_BASE, favorites)
        for step, watts in ((-1, 49), (-1, 48), (1, 49)):
            before = self.lcd()
            self.turn_multi(step)
            self.assert_power("HF SSB PWR", watts)
            self.assert_lcd_changed(before, region=(36, 28, 88, 9))
            self.assert_cat("PC;", f"PC{watts:03};")
            self.assert_ram(0xFF8CD6, cursor)
        self.tap("MULTI")
        self.assert_on_operating_screen()
        self.assertIsNone(self.toast(board="panel"))
        self.turn_multi(1)
        self.assert_cat("PC;", "PC049;")
        self.power_cycle()
        self.assert_cat("EX1601;", "EX1601049;")
        self.assert_ram(0xFF8CD6, cursor)
        self.assert_fram(FRAM_FAV_BASE, favorites)
        self.assert_wdt_healthy()

    def test_limits_timeout_and_next_f_tap(self):
        self.chord("F", "B")
        # RadioSim factory defaults select the 50 W variant. Let the stock
        # editor decide both limits; don't assume the same cap on hardware.
        for step, watts in ((1, 50), (-46, 5), (-1, 5), (1, 6)):
            self.turn_multi(step)
            self.assert_power("HF SSB PWR", watts)
        self.advance(2200)
        self.assert_power("HF SSB PWR", 6)
        self.advance(1100)
        self.assertIsNone(self.toast(board="panel"))
        self.turn_multi(1)
        self.assert_cat("PC;", "PC006;")
        self.tap("F")
        self.assert_in_flist()
        self.assert_wdt_healthy()

    def test_tx_cancels_without_rearming_on_rx(self):
        self.cat("FA014200000;")
        self.chord("F", "B")
        self.assert_power("HF SSB PWR", 50)
        self.ptt(True)
        self.assertTrue(self.ram(0xFF2011)[0] & 0x80)
        self.assert_ram(0xFF9060, bytes(4))
        self.turn_multi(-1)
        self.assert_ram(0xFF8DCC, bytes([50]))
        self.ptt(False)
        self.turn_multi(-1)
        self.assert_cat("PC;", "PC050;")
        self.assertIsNone(self.toast(board="panel"))
        self.assert_wdt_healthy()


class EmbeddedPowerTests(EmbeddedMainStack, LivePower, RadioTestCase):
    def test_other_page_exact_setting_even_with_f_still_down(self):
        # From the normal highlighted-row path, bind 16-03 to Shift+A.
        self.chord("F", "C")
        self.turn_multi(0x86 - 0x62)
        self.assert_in_menu("16-03", editing=False)
        self.long_hold("A")
        self.tap("F")
        self.assert_fram(FRAM_FAV_BASE, b"F\x86\x84\x62")
        self.chord("F", "CLAR")
        self.assert_softkeys("WDH", "DNR", "MON", board="panel")
        with self.hold("F", hold_ms=400):
            self.assert_softkey(0, "HFP", inverted=True, board="panel")
            self.tap("A")
            self.assert_power("HF PWR", 50)
            self.turn_multi(-1)
            self.assert_power("HF PWR", 49)
        self.turn_multi(-2)
        self.assert_power("HF PWR", 47)
        self.assert_cat("EX1603;", "EX1603047;")
        self.assert_cat("PC;", "PC050;")  # SSB; the idle-multi Shift dial didn't run
        self.tap("F")
        self.assert_on_operating_screen()
        self.assertIsNone(self.toast(board="panel"))
        self.cat("MD03;")
        self.assert_cat("PC;", "PC047;")
        self.power_cycle()
        self.assert_cat("PC;", "PC047;")
        self.assert_cat("EX1601;", "EX1601050;")
        self.chord("F", "A")
        self.assert_power("HF PWR", 47)
        self.assert_wdt_healthy()

    def test_return_to_stock_monitor_focus(self):
        self.chord("F", "CLAR")
        self.tap("C")
        self.assert_toast("MONITOR", board="panel")
        self.tap("F")  # stock closes the existing box first
        monitor = self.ram(0xFF8CE6)[0]
        self.chord("F", "B")
        self.assert_power("HF SSB PWR", 50)
        self.turn_multi(-1)
        self.assert_power("HF SSB PWR", 49)
        self.assert_ram(0xFF8CE6, bytes([monitor]))
        self.tap("MULTI")
        self.turn_multi(1)
        self.assert_toast("MONITOR", board="panel")
        self.assert_ram(0xFF8CE6, bytes([monitor + 1]))
        self.assert_cat("PC;", "PC049;")
        self.assert_wdt_healthy()

    def test_filled_identity_and_browse_only_version(self):
        self.assert_cat("VS;", self.vs_reply, wait_ms=500)
        image = bytearray(self.sim.fram_bytes())
        image[0x5800:0x5804] = b"F\x9c\x9b\x85"  # MAIN, reset, AM
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        for key, item in (("A", "18-01"), ("B", "17-01"), ("C", "16-02")):
            self.chord("F", key)
            self.assert_in_menu(item, editing=False)
            self.assert_ram(0xFF9060, bytes(4))
            if key == "A":
                self.assertIn(b"0CC-000QW3", self.ram(0xFF254A, 385))
            self.tap("F")
        self.sim.cat_write("ZZPE089105;")
        self.wait_until(lambda: self.ram(0xFF254A) == b"\x71", timeout_ms=3000)
        self.assert_ram(0xFF255F, b"MAIN:0CC-000QW3+81CF")
        self.assertIn(b"LCD", self.ram(0xFF2587, 20))
        self.assert_wdt_healthy()


class MenuFavoritesAcceptanceTests(LivePower, RadioTestCase):
    patches = ("key-bus", "menu-favorites")

    def test_shift_preview_shows_default_inverted_labels_and_restores_on_release(
        self,
    ) -> None:
        self.assert_on_operating_screen()
        stock_labels = tuple(k.label for k in self.softkeys()[:3])

        with self.hold("F"):
            self.assert_softkeys("KEY", "PWR", "BFO", inverted=(True, True, True))
            # PANEL MCU receives the same inverted preview labels over the wire link.
            self.assert_softkeys(
                "KEY", "PWR", "BFO", inverted=(True, True, True), board="panel"
            )

        self.assert_on_operating_screen()
        self.assert_softkeys(*stock_labels, inverted=(False, False, False))

    def test_default_browse_chords_recall_04_01_and_11_07(self) -> None:
        for key, expected_menu in (("A", "04-01"), ("C", "11-07")):
            with self.subTest(chord=f"F+{key}", expected=expected_menu):
                self.assert_on_operating_screen()
                self.chord("F", key)
                self.assert_in_menu(expected_menu, editing=False)
                # Exit menu back to operating screen for the next slot.
                self.tap("F")
                self.assert_on_operating_screen()

    def test_rebind_menu_favorite_on_radio_persists_across_power_cycle(self) -> None:
        # Open Menu via 2s [F] hold and scroll from 01-01 to 02-01 (+3 detents).
        self.long_hold("F", hold_ms=2250)
        self.assert_in_menu("01-01", editing=False)
        self.turn_multi(+3)
        self.assert_in_menu("02-01", editing=False)
        bound = self.menu_state()

        # Long-hold [A] in Menu browse mode to bind slot 0.
        self.long_hold("A")
        # FRAM should now record magic 'F' (0x46) and slot 0 = bound.index.
        self.assert_fram(FRAM_FAV_BASE, bytes([0x46, bound.index]))

        # Exit Menu back to operating screen and power-cycle the radio.
        self.tap("F")
        self.assert_on_operating_screen()
        self.power_cycle()

        # After cold boot from FRAM, [F]+[A] recalls 02-01 and previews its abbreviation.
        with self.hold("F"):
            self.assert_softkey(0, "CTR", inverted=True)
        self.chord("F", "A")
        self.assert_in_menu("02-01", editing=False)

    def test_rebind_flist_favorite_and_recall_from_operating_screen(self) -> None:
        # Open F-LIST and bind the highlighted function to slot B via [F] + [B].
        self.tap("F")
        self.assert_in_flist()
        self.chord("F", "B", pre_ms=150, key_ms=150)

        # Binding from F-LIST closes F-LIST automatically and stores 0xC0 + func_id in slot B.
        self.assert_on_operating_screen()
        slot_b = self.fram(FRAM_FAV_BASE + 2, 1)[0]
        self.assertGreaterEqual(slot_b, 0xC0)
        self.assertLessEqual(slot_b, 0xEA)

        # Power cycle and confirm the bound F-LIST label persists on Shift preview.
        self.power_cycle()
        with self.hold("F"):
            sk_b = self.softkeys()[1]
            self.assertTrue(sk_b.inverted)
            self.assertNotEqual(sk_b.label, "PWR")

    def test_recall_adjustable_favorites_and_turn_multi(self):
        for slot, fid in enumerate((3, 8, 10)):  # MON, NB, WDH
            with self.subTest(fid=fid):
                self.sim.restore(self._boot_snapshot)
                key = "ABC"[slot]
                self.tap("F")
                self.turn_multi(fid)
                self.chord("F", key, pre_ms=150)
                self.assert_fram(FRAM_FAV_BASE + 1 + slot, bytes([0xC0 + fid]))
                self.assert_on_operating_screen()
                self.chord("F", key)
                self.assert_ram(0xFF2426, bytes([fid]))
                self.assertTrue(self.ram(0xFF2024)[0] & 2)
                if fid == 10:
                    self.assertNotEqual(self.ram(0xFF247E, 2), bytes(2))
                    before = self.cat("SH0;")
                    self.turn_multi(1)
                    self.assertNotEqual(self.cat("SH0;"), before)
                else:
                    addr = 0xFF8CE6 if fid == 3 else 0xFF8DC5
                    level = self.ram(addr)[0]
                    self.turn_multi(1)
                    self.assertEqual(self.ram(addr)[0], level + 1)
                self.assert_ram(0xFF2426, bytes([fid]))

    def test_momentary_bind_rejected(self):
        for fid in (18, 19):
            with self.subTest(fid=fid):
                self.sim.restore(self._boot_snapshot)
                with self.hold("F"):
                    self.assert_softkey(0, "KEY", inverted=True)
                saved = self.fram(FRAM_FAV_BASE, 4)
                self.tap("F")
                self.tap("F")  # second grid starts at function 12
                self.turn_multi(fid - 12)
                self.assert_ram(0xFF8CF3, bytes([fid - 12]))
                self.chord("F", "A", pre_ms=150)
                self.assert_fram(FRAM_FAV_BASE, saved)
                self.assertFalse(self.ram(0xFF2018)[0] & 0x40)
                self.assertFalse(self.dsp().tx_active)

    def test_old_momentary_slots_cannot_key_or_hold_tx_watch(self):
        image = bytearray(self.sim.fram_bytes())
        image[FRAM_FAV_BASE : FRAM_FAV_BASE + 4] = bytes([0x46, 0xD2, 0xD3, 0x0C])
        self.sim.load_fram(bytes(image))
        self.power_cycle()
        self.cat("ST1;")
        for key in ("B", "A"):
            with self.subTest(key=key):
                self.chord("F", key)
                self.assertFalse(self.ram(0xFF2018)[0] & 0x40)
                self.assertFalse(self.ram(0xFF201C)[0] & 0x80)
                self.assertNotIn(self.ram(0xFF241C)[0], (18, 19))
                self.assertFalse(self.dsp().tx_active)
                self.assert_on_operating_screen()

    def test_ptt_after_shift_blocks_recall(self):
        for key in "ABC":
            with self.subTest(key=key):
                self.sim.restore(self._boot_snapshot)
                with self.hold("F", hold_ms=300):
                    self.ptt(True)
                    self.assertTrue(self.ram(0xFF2011)[0] & 0x80)
                    self.tap(key, settle_ms=50)
                    self.assertFalse(self.ram(0xFF2023)[0] & 8)
                self.ptt(False)
                self.assert_on_operating_screen()
