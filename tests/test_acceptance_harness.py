"""Offline unit tests for tools/acceptance.py (zero Yaesu firmware required)."""

from __future__ import annotations

import hashlib
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools.acceptance import (
    _SFL_CIPHER_TABLE,
    FLASH_PIN,
    FLASH_REVISION,
    LCD_FB_SIZE,
    MAIN_MENU_SELECTED_INDEX,
    MAIN_OP_PAYLOAD_BASE,
    MAIN_PANEL_POPUP_FLAGS,
    MAIN_RADIO_MODE_FLAGS,
    MAIN_SOFTKEY_FOCUS_TIMER,
    OP_OFF_DUAL_TX_BAR,
    OP_OFF_DUAL_TX_MODE,
    OP_OFF_OVERLAY_FLAGS,
    OP_OFF_SOFTKEY_0,
    OP_OFF_SUB_FREQ_FLAGS,
    OP_OFF_SUB_TEXT_LINE,
    OP_OFF_TOAST_CENTER,
    PANEL_OP_PAYLOAD_BASE,
    AcceptanceSession,
    EmbeddedMainStack,
    RadioTestCase,
    _apply_region_checked,
    _build_work_items,
    _order_modules_for_parallel,
    _run_module_worker,
    _run_work_item_worker,
    _select_shard,
    decode_sfl,
    decode_softkeys,
    decode_sub_line,
    decode_toast_text,
    discover_acceptance_modules,
    discover_flash_patches_dir,
    lcd_region_diff_count,
    load_menu_id_tables,
    parse_jobs,
    parse_shard,
    read_upstream_patch,
    set_active_session,
)
from tools.ci_acceptance_scope import classify_acceptance_scope, parse_nul_paths
from tools.patchbuild import Region


def _make_srec(rtype: str, addr: int, addr_len: int, data: bytes) -> str:
    payload = addr.to_bytes(addr_len, "big") + data
    count = len(payload) + 1
    chk = (~(count + sum(payload))) & 0xFF
    return f"S{rtype}{count:02X}{payload.hex().upper()}{chk:02X}"


def _encode_sfl(records: list[str]) -> bytes:
    """Encrypt standard S-records into Yaesu's .SFL additive cipher format."""
    out = [b"; synthetic SFL test fixture"]
    ctr = 0
    table = _SFL_CIPHER_TABLE
    for idx, rec in enumerate(records):
        if idx == 0 and rec.startswith("S0"):
            prefix = b"VS"
            body = rec[2:].encode("ascii")
        else:
            prefix = b""
            body = rec.encode("ascii")
        enc = bytearray(prefix)
        for b in body:
            enc.append((b + table[ctr]) & 0xFF)
            ctr = (ctr + 1) % len(table)
        out.append(bytes(enc))
    return b"\r\n".join(out) + b"\r\n"


class _FakeRadioSim:
    """In-memory RadioSim double for testing RadioTestCase offline."""

    def __init__(self, main_img: bytes = b"", panel_img: bytes = b"") -> None:
        self.main_img = main_img
        self.panel_img = panel_img
        self.main_ram = bytearray(0xC000)
        self.panel_ram = bytearray(0xC000)
        self.fram = bytearray(0x8000)
        self.lcd = bytearray(LCD_FB_SIZE)
        self.keys: dict[str, bool] = {}
        self.sim_ms = 0
        self.closed = False
        self.wdt_timeouts = (0, 0)
        self.cw_state = (False, False, False)
        self.fc50_state = (False, 0)
        self.af_pot = 0x80
        self.enc3_steps = 0

    def __enter__(self) -> _FakeRadioSim:
        return self

    def __exit__(self, *_exc: object) -> None:
        self.close()

    def close(self) -> None:
        self.closed = True

    def boot_to_operating(self, **_kwargs: object) -> int:
        self.sim_ms = 500
        return 500

    def step_ms(self, ms: int) -> None:
        self.sim_ms += ms

    def status(self) -> object:
        class _St:
            sim_ms = self.sim_ms
            tx_led = False
            rx_led = True
            main_wdt_enabled = True
            panel_wdt_enabled = True
            main_wdt_kicks = 500
            panel_wdt_kicks = 500
            main_wdt_max_gap_ms = 12
            panel_wdt_max_gap_ms = 3
            main_wdt_overflows = 0
            panel_wdt_overflows = 0

        return _St()

    def snapshot(self) -> bytes:
        return bytes(self.main_ram) + bytes(self.panel_ram) + bytes(self.lcd)

    def restore(self, state: bytes) -> None:
        n_ram = 0xC000
        self.main_ram[:] = state[:n_ram]
        self.panel_ram[:] = state[n_ram : 2 * n_ram]
        self.lcd[:] = state[2 * n_ram : 2 * n_ram + LCD_FB_SIZE]

    def key_down(self, key: str | int) -> None:
        self.keys[str(key)] = True

    def key_up(self, key: str | int) -> None:
        self.keys[str(key)] = False

    def turn_multi(self, _delta: int, **_kwargs: object) -> None:
        pass

    def turn_main_dial(self, _delta: int, **_kwargs: object) -> None:
        pass

    def set_ptt(self, **_kwargs: object) -> None:
        pass

    def set_cw_key(
        self, *, dot: bool = False, dash: bool = False, tx_req: bool = False
    ) -> None:
        self.cw_state = (dot, dash, tx_req)

    def set_fc50(self, *, attached: bool = True, wait_ms: int = 250) -> None:
        self.fc50_state = (attached, wait_ms)

    def turn_enc3(self, steps: int, **_kwargs: object) -> None:
        self.enc3_steps += steps

    def set_af_pot(self, value: int) -> None:
        self.af_pot = value

    def set_wdt_timeout(self, *, main_ms: int = 0, panel_ms: int = 0) -> None:
        self.wdt_timeouts = (main_ms, panel_ms)

    def set_meters(self, **_kwargs: object) -> None:
        pass

    def cat(self, cmd: str, **_kwargs: object) -> str:
        return f"OK:{cmd}"

    def lcd_bytes(self) -> bytes:
        return bytes(self.lcd)

    def fram_bytes(self) -> bytes:
        return bytes(self.fram)

    def read_main_ram(self, addr: int) -> int:
        return self.main_ram[addr - 0xFF0000]

    def read_main_ram_bytes(self, addr: int, length: int) -> bytes:
        off = addr - 0xFF0000
        return bytes(self.main_ram[off : off + length])

    def read_panel_ram(self, addr: int) -> int:
        return self.panel_ram[addr - 0xFF0000]


class _FakeRadioSimModule:
    RadioSim = _FakeRadioSim

    @staticmethod
    def render_lcd_braille(_fb: bytes) -> list[str]:
        return ["(synthetic lcd)"]


class AcceptanceHarnessOfflineTests(unittest.TestCase):
    def test_embedded_fixture_only_fills_template_slots(self):
        image = bytearray(b"\xff" * 0x43100)
        with self.assertRaisesRegex(ValueError, "slot at 0x43000"):
            EmbeddedMainStack.fill_slots(bytes(image))
        image[0x43000:0x4300A] = b"000-000000"
        image[0x4300C:0x43020] = b"MAIN:000-000000+0000"
        image[0x43020:0x430A0] = b"VS000-000000,0000,stock;".ljust(128, b"\0")
        out = EmbeddedMainStack.fill_slots(bytes(image))
        self.assertEqual(len(out), len(image))
        self.assertEqual(out[:0x43000], image[:0x43000])
        self.assertEqual(out[0x4300A:0x4300C], b"\xff\xff")
        self.assertEqual(out[0x4309F], 0)
        self.assertEqual(out[0x430A0:], image[0x430A0:])
        self.assertIn("build-version", EmbeddedMainStack.patches)

    def test_watchdog_budget(self):
        args = {"stock_main": b"", "stock_panel": b"", "radiosim_mod": None}
        self.assertEqual(AcceptanceSession(**args).wdt_timeout_ms, 350)
        for invalid in (0, 351):
            with self.assertRaisesRegex(ValueError, "wdt_timeout_ms"):
                AcceptanceSession(**args, wdt_timeout_ms=invalid)

    def test_decode_sfl_round_trip_and_errors(self) -> None:
        recs = [
            _make_srec("0", 0, 2, b"HDR"),
            _make_srec("2", 0x001234, 3, bytes.fromhex("DEADBEEF")),
            _make_srec("3", 0x040000, 4, bytes.fromhex("CAFEBABE")),
            _make_srec("7", 0x000000, 4, b""),
        ]
        sfl = _encode_sfl(recs)
        img = decode_sfl(sfl)
        self.assertEqual(len(img), 393216)
        self.assertEqual(img[0x001234:0x001238], bytes.fromhex("DEADBEEF"))
        self.assertEqual(img[0x040000:0x040004], bytes.fromhex("CAFEBABE"))
        self.assertEqual(img[0], 0xFF)

        with self.assertRaises(ValueError):
            decode_sfl(b"not an sfl file\n")

        # Corrupt one byte inside the encrypted S2 record to trigger checksum failure
        bad = bytearray(sfl)
        bad[-25] ^= 0x01
        with self.assertRaises(ValueError):
            decode_sfl(bytes(bad))

    def test_payload_decoders_and_menu_table(self) -> None:
        payload = bytearray(184)
        # Softkeys: [KEY (inv), PWR (inv), BFO (inv), PG2 (inv)]
        entries = [
            (0x83, b"KEY  "),
            (0x83, b"PWR  "),
            (0x03, b"BFO  "),
            (0x83, b"PG2  "),
        ]
        for i, (attr, text) in enumerate(entries):
            off = OP_OFF_SOFTKEY_0 + i * 6
            payload[off] = attr
            payload[off + 1 : off + 6] = text

        sk = decode_softkeys(bytes(payload))
        self.assertEqual([k.label for k in sk], ["KEY", "PWR", "BFO", "PG2"])
        self.assertEqual([k.inverted for k in sk], [True, True, False, True])

        self.assertIsNone(decode_sub_line(bytes(payload)))
        payload[OP_OFF_SUB_FREQ_FLAGS] = 0x01
        payload[OP_OFF_SUB_TEXT_LINE : OP_OFF_SUB_TEXT_LINE + 15] = b"MLT:HF SSB PWR "
        self.assertEqual(decode_sub_line(bytes(payload)), "MLT:HF SSB PWR")

        payload[OP_OFF_TOAST_CENTER : OP_OFF_TOAST_CENTER + 28] = (
            b"HF SSB PWR        50W       "
        )
        self.assertEqual(decode_toast_text(bytes(payload)), "HF SSB PWR        50W")

        id_to_idx, idx_to_id = load_menu_id_tables()
        self.assertEqual(len(id_to_idx), 159)
        self.assertEqual(id_to_idx["04-01"], 0x0C)
        self.assertEqual(id_to_idx["16-01"], 0x84)
        self.assertEqual(idx_to_id[0x84], "16-01")

    def test_apply_region_checked_guards_collisions_and_expect(self) -> None:
        buf = bytearray(b"\xff" * 64)
        written = bytearray(64)
        _apply_region_checked(
            buf, written, Region(8, b"\x11\x22", erased=True), board="main", owner="p1"
        )
        self.assertEqual(buf[8:10], b"\x11\x22")
        with self.assertRaises(ValueError):
            _apply_region_checked(
                buf, written, Region(9, b"\x33\x44"), board="main", owner="p2"
            )
        with self.assertRaises(ValueError):
            _apply_region_checked(
                buf,
                written,
                Region(16, b"\xaa", expect=b"\x00"),
                board="main",
                owner="p3",
            )

    def test_upstream_fingerprint_uses_pristine_stock_for_both_boards(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stock = {"main": b"abc", "panel": b"xyz"}
            session = AcceptanceSession(
                stock_main=stock["main"],
                stock_panel=stock["panel"],
                radiosim_mod=_FakeRadioSimModule,
                flash_patches_dir=root,
            )

            def write(name, offset):
                targets = {
                    board: {
                        "base_size": len(image),
                        "base_sha256": hashlib.sha256(image).hexdigest(),
                        "regions": [
                            {
                                "offset": offset,
                                "hex": "21",
                                "expect": image[offset : offset + 1].hex(),
                            }
                        ],
                    }
                    for board, image in stock.items()
                }
                path = root / f"{name}.patch.json"
                path.write_text(json.dumps({"targets": targets}))
                return path, targets

            write("first", 0)
            path, targets = write("second", 1)

            def stack():
                return session.build_stack(upstream_patches=("first", "second"))

            self.assertEqual(stack(), (b"!!c", b"!!z"))
            for board in stock:
                for field, value, error in (
                    ("base_size", 4, "expected 4 bytes"),
                    ("base_sha256", "0" * 64, "SHA-256 mismatch"),
                    ("base_size", None, "stock fingerprint"),
                    ("base_sha256", None, "stock fingerprint"),
                ):
                    with self.subTest(board=board, field=field, value=value):
                        bad = targets[board].copy()
                        if value is None:
                            del bad[field]
                        else:
                            bad[field] = value
                        path.write_text(
                            json.dumps({"targets": {**targets, board: bad}})
                        )
                        with self.assertRaisesRegex(ValueError, error):
                            stack()

    def test_lcd_region_diff_count(self) -> None:
        a = bytearray(LCD_FB_SIZE)
        b = bytearray(LCD_FB_SIZE)
        # Flip 2 pixels in page 4 (y=32, 33) at x=25
        b[4 * 160 + 25] = 0b00000011
        self.assertEqual(lcd_region_diff_count(bytes(a), bytes(b)), 2)
        self.assertEqual(
            lcd_region_diff_count(bytes(a), bytes(b), region=(20, 32, 20, 8)), 2
        )
        self.assertEqual(
            lcd_region_diff_count(bytes(a), bytes(b), region=(0, 0, 160, 16)), 0
        )

    def test_discover_flash_patches_dir_accepts_checkout_root_or_patches_subdir(
        self,
    ) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "891flash"
            patches_dir = root / "patches"
            patches_dir.mkdir(parents=True)
            (patches_dir / "ft891_dummy.patch.json").write_text("{}", encoding="utf-8")

            self.assertEqual(discover_flash_patches_dir(root), patches_dir.resolve())
            self.assertEqual(
                discover_flash_patches_dir(patches_dir), patches_dir.resolve()
            )

            with patch.dict(os.environ, {"FT891_FLASH_DIR": str(root)}):
                self.assertEqual(discover_flash_patches_dir(), patches_dir.resolve())
                with self.assertRaisesRegex(RuntimeError, "No 891flash patches"):
                    discover_flash_patches_dir(root / "missing")

    def test_pinned_upstream_bytes_checked_before_parsing(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "ft891_quickdial_fine.patch.json"
            raw = b"{}"
            path.write_bytes(raw)
            self.assertRegex(FLASH_REVISION, r"^[A-Za-z0-9._][A-Za-z0-9._/-]*$")
            for digest in FLASH_PIN["recommended_sha256"].values():
                self.assertRegex(digest, r"^[0-9a-f]{64}$")
            session = AcceptanceSession(
                stock_main=b"a",
                stock_panel=b"b",
                radiosim_mod=_FakeRadioSimModule,
                flash_patches_dir=path.parent,
            )
            with self.assertRaisesRegex(ValueError, "patch SHA-256 mismatch"):
                session.build_stack(upstream_patches=("ft891_quickdial_fine",))
            with patch.dict(
                FLASH_PIN["recommended_sha256"],
                {"ft891_quickdial_fine": hashlib.sha256(raw).hexdigest()},
            ):
                self.assertEqual(read_upstream_patch(path), raw)
                path.write_bytes(raw + b"\n")
                with self.assertRaisesRegex(ValueError, "patch SHA-256 mismatch"):
                    read_upstream_patch(path)

    def test_radio_test_case_assertions_with_fake_sim(self) -> None:
        session = AcceptanceSession(
            stock_main=b"\xff" * 64,
            stock_panel=b"\xff" * 64,
            radiosim_mod=_FakeRadioSimModule,
            boot_settle_ms=600,
        )
        set_active_session(session)
        try:

            class _SyntheticRadioCase(RadioTestCase):
                patches = ()

                def runTest(self) -> None:
                    self.assert_on_operating_screen()
                    # Populate synthetic softkeys, sub-line, toast, dual-TX wire bytes
                    off = MAIN_OP_PAYLOAD_BASE - 0xFF0000
                    self.sim.main_ram[
                        off + OP_OFF_SOFTKEY_0 : off + OP_OFF_SOFTKEY_0 + 6
                    ] = bytes([0x83]) + b"KEY  "
                    self.assert_softkey(0, "KEY", inverted=True)

                    self.sim.main_ram[off + OP_OFF_SUB_FREQ_FLAGS] = 0x01
                    self.sim.main_ram[
                        off + OP_OFF_SUB_TEXT_LINE : off + OP_OFF_SUB_TEXT_LINE + 15
                    ] = b"MLT:HF SSB PWR "
                    self.assert_sub_line("MLT:HF SSB PWR")

                    self.sim.main_ram[
                        MAIN_SOFTKEY_FOCUS_TIMER - 0xFF0000 : MAIN_SOFTKEY_FOCUS_TIMER
                        - 0xFF0000
                        + 2
                    ] = (100).to_bytes(2, "big")
                    self.sim.main_ram[
                        off + OP_OFF_TOAST_CENTER : off + OP_OFF_TOAST_CENTER + 28
                    ] = b"HF SSB PWR          50W     "
                    self.sim.main_ram[off + OP_OFF_OVERLAY_FLAGS] = 0x08
                    self.assert_no_toast()  # text + timer without center enable
                    self.sim.main_ram[off + OP_OFF_OVERLAY_FLAGS] |= 1
                    self.assert_toast("50W")

                    self.sim.main_ram[off + OP_OFF_DUAL_TX_MODE] = 0x82  # SWR
                    self.sim.main_ram[off + OP_OFF_DUAL_TX_BAR] = 18
                    poff = PANEL_OP_PAYLOAD_BASE - 0xFF0000
                    self.sim.panel_ram[poff + OP_OFF_DUAL_TX_MODE] = 0x82
                    self.sim.panel_ram[poff + OP_OFF_DUAL_TX_BAR] = 18
                    self.assert_dual_tx_meter("SWR", min_bar=10, max_bar=30)

                    # New WDT, CW key, FC-50, enc3, and AF pot helpers
                    self.assertEqual(self.sim.wdt_timeouts, (350, 350))
                    self.assert_wdt_healthy()
                    self.cw_key(dot=True, dash=False, settle_ms=10)
                    self.assertEqual(self.sim.cw_state, (True, False, False))
                    self.set_fc50(attached=True, wait_ms=300, settle_ms=10)
                    self.assertEqual(self.sim.fc50_state, (True, 300))
                    self.turn_enc3(2, settle_ms=10)
                    self.assertEqual(self.sim.enc3_steps, 2)
                    self.set_af_pot(0x9A, settle_ms=10)
                    self.assertEqual(self.sim.af_pot, 0x9A)

                    self.sim.main_ram[MAIN_RADIO_MODE_FLAGS - 0xFF0000] = 0x08
                    self.sim.main_ram[MAIN_MENU_SELECTED_INDEX - 0xFF0000] = 0x84
                    self.assert_in_menu("16-01", editing=False)

                    self.sim.main_ram[MAIN_RADIO_MODE_FLAGS - 0xFF0000] = 0x00
                    self.sim.main_ram[MAIN_PANEL_POPUP_FLAGS - 0xFF0000] = 0x80
                    self.assert_in_flist()

                    self.assert_cat("FA", "OK:FA;")

                    # wait_until advances simulated time until predicate becomes truthy
                    start_ms = self.sim.sim_ms
                    elapsed = self.wait_until(
                        lambda: self.sim.sim_ms >= start_ms + 120,
                        timeout_ms=500,
                        poll_ms=50,
                    )
                    self.assertEqual(elapsed, 150)

            _SyntheticRadioCase.setUpClass()
            try:
                tc = _SyntheticRadioCase()
                tc.setUp()
                tc.runTest()
                tc.tearDown()
            finally:
                _SyntheticRadioCase.tearDownClass()
        finally:
            set_active_session(None)
            session.close()

    def test_parse_jobs_and_parallel_module_ordering(self) -> None:
        self.assertGreaterEqual(parse_jobs("auto"), 1)
        self.assertGreaterEqual(parse_jobs(None), 1)
        self.assertEqual(parse_jobs("4"), 4)
        self.assertEqual(parse_jobs(2), 2)
        for bad in ("0", "-1", "abc", 0, -2, True):
            with self.assertRaises(ValueError):
                parse_jobs(bad)

        from tools.patchbuild import ROOT

        mods = [
            ROOT / "patches" / "band-filters" / "test_acceptance.py",
            ROOT / "patches" / "menu-favorites" / "test_acceptance.py",
            ROOT / "tests" / "acceptance" / "test_recommended_pack.py",
        ]
        ordered = _order_modules_for_parallel(mods)
        self.assertEqual(
            ordered,
            [
                ROOT / "tests" / "acceptance" / "test_recommended_pack.py",
                ROOT / "patches" / "menu-favorites" / "test_acceptance.py",
                ROOT / "patches" / "band-filters" / "test_acceptance.py",
            ],
        )

    def test_worker_preserves_setup_class_skip_diagnostics(self) -> None:
        with tempfile.TemporaryDirectory(prefix="ft891-skip-worker-") as tmp:
            mod_path = Path(tmp) / "test_skip_class.py"
            mod_path.write_text(
                "import unittest\n"
                "class SkippedSuite(unittest.TestCase):\n"
                "    @classmethod\n"
                "    def setUpClass(cls):\n"
                "        raise unittest.SkipTest('missing optional 891flash')\n"
                "    def test_never_runs(self):\n"
                "        self.fail('should be skipped')\n",
                encoding="utf-8",
            )
            res = _run_module_worker(mod_path, 0, None, 2)
            self.assertTrue(res["ok"])
            self.assertEqual(res["tests_run"], 0)
            self.assertEqual(res["skipped"], 1)
            self.assertIn("missing optional 891flash", res["output"])

    def test_parse_shard_and_balanced_work_item_sharding(self) -> None:
        self.assertEqual(parse_shard(None), (1, 1))
        self.assertEqual(parse_shard(""), (1, 1))
        self.assertEqual(parse_shard("1/2"), (1, 2))
        self.assertEqual(parse_shard("2/2"), (2, 2))
        for bad in ("0/2", "3/2", "1/0", "1", "a/b", "1/2/3"):
            with self.assertRaises(ValueError):
                parse_shard(bad)

        modules = discover_acceptance_modules()
        items = _build_work_items(modules, max_class_chunk=4)
        self.assertGreater(len(items), len(modules))
        for item in items:
            self.assertLessEqual(len(item.method_names), 4)

        shard1 = _select_shard(items, 1, 2)
        shard2 = _select_shard(items, 2, 2)
        self.assertTrue(shard1)
        self.assertTrue(shard2)
        labels1 = {item.label for item in shard1}
        labels2 = {item.label for item in shard2}
        self.assertEqual(labels1 & labels2, set())
        self.assertEqual(labels1 | labels2, {item.label for item in items})
        load1 = sum(item.weight for item in shard1)
        load2 = sum(item.weight for item in shard2)
        self.assertLessEqual(abs(load1 - load2), max(item.weight for item in items))

    def test_work_item_worker_runs_only_selected_methods_and_preserves_skips(
        self,
    ) -> None:
        with tempfile.TemporaryDirectory(prefix="ft891-chunk-worker-") as tmp:
            mod_path = Path(tmp) / "test_chunks.py"
            mod_path.write_text(
                "import unittest\n"
                "class MultiTests(unittest.TestCase):\n"
                "    def test_a(self):\n"
                "        self.assertEqual(1, 1)\n"
                "    def test_b(self):\n"
                "        self.assertEqual(2, 2)\n"
                "    def test_c(self):\n"
                "        self.fail('should not run in chunk 1')\n"
                "class SkipTests(unittest.TestCase):\n"
                "    @classmethod\n"
                "    def setUpClass(cls):\n"
                "        raise unittest.SkipTest('missing optional dep')\n"
                "    def test_skipped(self):\n"
                "        self.fail('should be skipped')\n",
                encoding="utf-8",
            )
            items = _build_work_items([mod_path], max_class_chunk=2)
            multi_chunk_1 = next(
                i
                for i in items
                if i.class_name == "MultiTests" and "test_a" in i.method_names
            )
            self.assertEqual(multi_chunk_1.method_names, ("test_a", "test_b"))
            res = _run_work_item_worker(multi_chunk_1, 0, 2)
            self.assertTrue(res["ok"])
            self.assertEqual(res["tests_run"], 2)

            skip_item = next(i for i in items if i.class_name == "SkipTests")
            skip_res = _run_work_item_worker(skip_item, 1, 2)
            self.assertTrue(skip_res["ok"])
            self.assertEqual(skip_res["skipped"], 1)
            self.assertIn("missing optional dep", skip_res["output"])

    def test_ci_acceptance_scope_fails_closed(self) -> None:
        self.assertEqual(
            classify_acceptance_scope([]),
            (True, "<empty changed-file list>"),
        )
        for bad in ("../outside.md", "/abs.md", "docs\\win.md", ""):
            run, _ = classify_acceptance_scope([bad])
            self.assertTrue(run, f"expected fail-closed for {bad!r}")

        self.assertEqual(
            classify_acceptance_scope(
                [
                    "docs/BENCH.md",
                    "CHANGELOG.development.md",
                    "changelog/2026-12-13/example.toml",
                    "README.md",
                    "AGENTS.md",
                ]
            ),
            (False, None),
        )
        for trigger in (
            "patches/menu-favorites/patch.toml",
            "tools/acceptance.py",
            "tools/ci_acceptance_scope.py",
            "data/891flash.toml",
            ".github/workflows/check.yml",
            "tests/test_acceptance_harness.py",
        ):
            run, why = classify_acceptance_scope(["docs/BENCH.md", trigger])
            self.assertTrue(run, f"expected trigger for {trigger}")
            self.assertEqual(why, trigger)

        self.assertEqual(
            parse_nul_paths("docs/a.md\0README.md\0"), ["docs/a.md", "README.md"]
        )


if __name__ == "__main__":
    unittest.main()
