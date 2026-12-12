# Changelog

See [new notes](changelog/) or run [`mise run changelog`](CONTRIBUTING.md#changelog) for the complete log, including the history below.

This repository tracks FT-891 firmware patches and tooling directly on `main` without versioned releases. Entries are grouped under reverse-chronological `YYYY-MM-DD` headings rather than an `Unreleased` section.

## 2026-12-12

### Added

- Add [`panel-relay`](patches/panel-relay/README.md), an experimental buffered forwarding loop in MAIN. [CPU tests](patches/panel-relay/identification.md) show why even a valid map can't identify the running relay or predict long replies ([#83](https://github.com/rwjblue/ft-891-patches/issues/83), [Study #215](https://github.com/rwjblue/ft-891-firmware-study/issues/215)).

### Changed

[December 12 changes](changelog/2026-12-12/)

### Fixed

[December 12 fixes](changelog/2026-12-12/)

## 2026-12-11

### Added

- Add a dual-MCU acceptance test harness (`tools/acceptance.py`, `mise/tasks/test-acceptance`, offline tests in `tests/test_acceptance_harness.py`) built on `ft-891-firmware-study`'s `RadioSim` with per-stack cold-boot snapshot/restore isolation, parallel multi-process suite execution (`-j`/`--jobs`, defaulting to `auto`), direct `.ZIP`/`.SFL` decoding and SHA-256 verification against `data/stock-2022-12.toml`, high-level operator actions (`tap`, `hold`, `chord`, `long_hold`, `turn_multi`, `turn_vfo`, `ptt`, `set_meters`, `cat`, `power_cycle`, `wait_until`), and LCD/wire/FRAM/RAM/CAT assertions (`assert_softkeys`, `assert_sub_line`, `assert_toast`, `assert_in_menu`, `assert_dual_tx_meter`, `assert_lcd_changed`, `assert_lcd_diff_against_stock`). Require acceptance suites for all patches (`patches/*/test_acceptance.py`) and test the 13-mod Recommended Pack integration suite (`tests/acceptance/test_recommended_pack.py`).

### Changed

- Keep image-backed and stackable patch builds outside Git/jj, including with `--overwrite`. Export RAM, FRAM and slot claims in patch JSON. Check upstream ROM hook collisions, scratch symbols and experimental arena bounds offline.
- Switch `tools/simrun.py` and `.github/workflows/check.yml` (`H8SX Build & Sim`) to build and run `ft-891-firmware-study`'s clean-room MIT `h8sx_elf_run` simulator automatically, removing `mise.sim.toml`, `mise/build-sim.sh`, and GPL `mise/sim-single-register.patch` (sharing the `h8-binutils` CI cache across jobs and making the repo 100% MIT-licensed).

### Fixed

- Keep `quick-tune` capped at 5 W through aborts and overlapping TX until RX teardown finishes. Restore the RX working VFO after band checks and put the SWR badge in the correct PANEL field (#43).
- Release `idle-multi` focus when WIDTH is off or unsupported. Preserve menu and function indices across stock calls, defer to stock during TX and avoid a duplicate MULTI click (#45).
- Fix `profiles` recall overwriting memory channels or targeting the SPLIT TX VFO. Refresh DSP settings, restore DATA-FM, bound runtime levels and consume the MULTI release (#46). Check RX at save and recall, commit a CRC-protected v2 slot last, and reject legacy or damaged profiles before applying settings (#51).
- Block `menu-favorites` from latching MOX, TXW or manual ATAS drive, ignore Shift chords during TX and keep MULTI focused on the recalled function or DSP bar (#44).
- Fix `patches/softkey-pages` (`entry.s`, `softkey_pages.h`, `test_sim.s`) Page 2 slot B default function ID from `12` (`MTR`) to `15` (`DNR`), matching the documented `WDH`/`DNR`/`MON` defaults (caught by the new real-firmware acceptance suite).
- Fix `patches/idle-multi` menu-dial toast label offset (`menu_labels + 15` instead of `+ 6`) so live menu toasts display the 20-char item title rather than the group prefix.

## 2026-12-10

### Added

- Add `patches/dual-tx-meter`: simultaneous dual TX meters on the operating screen for MAIN `01-10` + PANEL `01-01` (MAIN `0x41100` 148 B + `0x022f94` hook, PANEL `0x10000` 200 B + `0x0024c6` hook, 0 B RAM, 0 B FRAM), carrying 2 bytes in unused `0x20` payload offsets `168..169` (`0xff253c`–`0xff253d` → `0xff2a03`–`0xff2a04`) with smart auto-pairing (`PO`↔`SWR`, `ALC`→`PO`, `COMP`→`ALC`, `ID`→`PO`) and Page 4 framed rendering that stacks cleanly with `voltmeter` and all `key-bus` patches (addresses [#5](https://github.com/rwjblue/ft-891-patches/issues/5)).
- Add `patches/softkey-pages`: two-page `[A]`/`[B]`/`[C]` soft-key toggle on `[F]` + `[CLAR]` for MAIN `01-10` (`requires = ["key-bus"]`, `conflicts = ["modekeys"]`, `0x40f00`, 476 B cave, 10 B RAM at `0xFF900c`–`0xFF9015`, 8 B FRAM at `0x5807`–`0x580e`), leaving plain `[CLAR]` untouched for RIT/XIT ([#18](https://github.com/rwjblue/ft-891-patches/pull/18), addresses [#1](https://github.com/rwjblue/ft-891-patches/issues/1)).
- Add `patches/idle-multi`: two-dial idle and shifted (`[F]` + turn) MULTI knob patch for MAIN `01-10` (`requires = ["key-bus"]`, `0x40900`, 1476 B cave, 6 B RAM at `0xFF9006`–`0xFF900b`, 3 B FRAM at `0x5804`–`0x5806`) supporting both adjustable `F-LIST` functions and editable numbered Menu items (e.g., `16-01 HF SSB PWR`) with live operating-screen toasts and on-radio binding via long-hold `MULTI` (Dial 1) and `[F]` + push `MULTI` (Dial 2) ([#16](https://github.com/rwjblue/ft-891-patches/pull/16), addresses [#3](https://github.com/rwjblue/ft-891-patches/issues/3)).
- Add `patches/key-bus`: shared 32-key dispatch bus for MAIN `01-10` (0 B RAM, 0 B FRAM, 432 B cave at `0x40280`, 640 B reserved erased pointer tables at `0x40000`–`0x4027f` for `press`, `short_release`, `long_hold`, `multi_press`, and `[F]`-chord) so composable feature patches stack cleanly without touching stock key-dispatch ROM, and migrate `patches/menu-favorites` onto `key-bus` slots `2`/`3`/`5` (`0x40500`, 804 B) ([#15](https://github.com/rwjblue/ft-891-patches/pull/15)).
- Pointer-table (`[[target.*.ptr]]`), reserved erased slot-table (`[[allocations.main_slots]]` / `[[allocations.panel_slots]]`), and patch dependency (`id` / `requires` / `conflicts`) support across `tools/patchbuild.py`, `tools/check_allocations.py`, `tools/verify_patches.py`, and `tools/new_patch.py` so composable patches can attach to shared erased vector buses without touching stock key-dispatch ROM ([#14](https://github.com/rwjblue/ft-891-patches/pull/14), [#17](https://github.com/rwjblue/ft-891-patches/pull/17)).
- Cached `H8SX Build & Sim (ubuntu-latest)` GitHub Actions CI job running H8SX linking, static disassembly audits, the simulator gate, and every `patches/*/test_sim.s` suite on every push and pull request ([#12](https://github.com/rwjblue/ft-891-patches/pull/12)).
- Patch completeness verifier & H8SX static disassembly auditor (`tools/verify_patches.py`, `mise -E h8 run verify-patches`, `mise -E h8 -E sim run verify-all`) checking required companion files, catalog sync, cave branch-range bounds, declared call targets, hook encodings, and known simulator hazard opcodes, plus `mise run new-patch` (`tools/new_patch.py`) scaffolder for free cave/RAM/FRAM allocations ([#11](https://github.com/rwjblue/ft-891-patches/pull/11)).
- Add `patches/menu-favorites`: 3 on-radio customizable shortcuts (`[F]` + `[A]`/`[B]`/`[C]`) for MAIN `01-10` supporting both numbered menu items (`01-01`–`18-03`) and F-LIST functions (`0`–`42`), persisted in 4 B of external FRAM (`0x5800`–`0x5803`) and 6 B of MAIN RAM (`0xFF9000`–`0xFF9005`), with host C unit tests, H8SX CPU simulator tests, and hardware bench card, leaving `[CLAR]` and `[F]` + `[CLAR]` untouched for RIT/XIT and future soft-key paging ([#8](https://github.com/rwjblue/ft-891-patches/pull/8), [#10](https://github.com/rwjblue/ft-891-patches/pull/10), addresses [#2](https://github.com/rwjblue/ft-891-patches/issues/2), [#4](https://github.com/rwjblue/ft-891-patches/issues/4)).
- Self-contained `patch.toml` → `891flash` JSON compiler (`mise run build-patch`), upstream flash-cave/RAM/FRAM collision checker (`tools/check_allocations.py`), host C unit test runner (`mise run test-c`), and H8SX CPU simulator harness (`mise -E h8 -E sim run test-sim`) ([#7](https://github.com/rwjblue/ft-891-patches/pull/7)).
- Initial repository scaffold, offline CI (`mise run check`), public-file guard, and patch-idea issue template.

### Fixed

- Require explicit `size` on `[[target.*.place]]` entries during allocation overlap checks (instead of silently falling back to 1 byte) and detect cross-patch flash hook/edit overlaps ([#9](https://github.com/rwjblue/ft-891-patches/pull/9)).
