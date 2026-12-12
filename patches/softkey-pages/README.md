# Two-Page Soft-Key Toggle (`softkey-pages`)

Doubles your front-panel `[A]`/`[B]`/`[C]` soft keys from **3 to 6** by letting **`[F]` + `[CLAR]`** flip between two independent customizable pages — while leaving plain **`[CLAR]`** 100% stock for RIT/XIT (`05-18 CLAR SELECT`) and Menu default-reset.

![FT-891 160x48 LCD mockup showing Page 1 soft keys, holding [F] to preview PG2 above [CLAR], and the toggled Page 2 soft keys WDH DNR MON](../../docs/mockups/softkey-pages.png)

*Original 0.1 mockup. The red highlights are for illustration. Version 0.2 also shows the current page on the left.*

> **0.2: simulator only (`cpu`).** Partial radio check on [2026-12-12, MAIN build `0CC-000QW3`](../../docs/bench-2026-12-12.md) (v0.1, `7e9b167fc18b…` only). F + CLAR changed the A/B/C labels. The double beep initially sounded like cancellation ([#69](https://github.com/rwjblue/ft-891-patches/issues/69)). No rebind or persistence check. See the [open bench checks](bench-card.md).

## How to use it

- **Which page am I on?** Look for **`P1`** or **`P2`** on the left of the normal RX screen, usually just above the soft keys. The badge stays put while you preview the other page. Stock indicators take priority: if all five left slots are busy, there is no badge. You can still hold `[F]` briefly to see the **other** page above `[CLAR]`.
- **Flip between Page 1 and Page 2:** From the normal receive operating screen (no menu, pop-up, or list open), **hold `[F]`** and **tap `[CLAR]`**.
  - After holding `[F]` for ~250 ms, the 4th bottom box (`CLA`, directly above `[CLAR]`) flips to an inverted **`PG2`** (while on Page 1) or **`PG1`** (while on Page 2) so you can see which page you are switching to.
  - Tapping `[CLAR]` plays the confirmation beep and swaps both the `[A]`/`[B]`/`[C]` labels and their button actions immediately.
- **First-boot defaults:**
  - **Page 1** is seeded automatically from whatever `[A]`/`[B]`/`[C]` soft keys you already have configured on your radio (so nothing is overwritten).
  - **Page 2** starts with **`WDH`**, **`DNR`**, **`MON`**.
- **Customize either page on the radio:** Use the normal stock **`F-LIST`** gesture (short-tap `[F]`, highlight any function, long-hold `[A]`, `[B]`, or `[C]`) on whichever page is active. Whenever you flip pages, `softkey-pages` snapshots your current `[A]`/`[B]`/`[C]` assignments into the departing page, loads the incoming page, and saves both pages to FRAM so they survive power cycles.
- **Plain `[CLAR]` is untouched:** Quick-tapping `[CLAR]` still toggles RIT/XIT on the operating screen, and pressing `[CLAR]` while editing a Menu item still resets it to default.

## Stacking & compatibility

- **Target:** MAIN `01-10` only (no PANEL or DSP patch).
- **Requires:** [`key-bus`](../key-bus/README.md).
- Page changes are blocked during TX, even if `[F]` was pressed in RX. A page change closes any active DSP auxiliary bar.
- **Conflicts:** `modekeys` (upstream [`ft891_modekeys`](https://github.com/fventuri/891flash/tree/main/patch-src/modekeys) also swaps `0xFF8CEE`–`0xFF8CF0` automatically on mode changes).
- **Stacks cleanly with:** [`menu-favorites`](../menu-favorites/README.md), [`idle-multi`](../idle-multi/README.md), [`dual-tx-meter`](../dual-tx-meter/README.md), [`band-filters`](../band-filters/README.md), and published `891flash` mods (`voltmeter`, `bandupdown`, `quickdial_fine`, `waitdefer`, `ifshift_preserve`, `scope`).

## Technical details

### How it works

The two `key-bus` slots handle switching and preview. A separate MAIN display hook identifies the active page, even if both sets of keys are identical:

- At `0x022F42`, call the stock label formatter first. For normal RX frames (`0x20`, scope off), scan the [left status slots](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/panel.md) at payload offsets 72 down to 56. Write the two-character badge only where the visibility bit is clear. Leave the four key labels, right column and overlay fields alone.
- The first badge, preview or toggle after boot reads FRAM `0x5807`–`0x580E` into the existing cache. Invalid records initially use the live keys for `P1` and `WDH`, `DNR`, `MON` for `P2`. The stored indices remain `0` and `1`. Neither displaying nor previewing a page saves anything.
- On each `[F]` + `[CLAR]` chord, it snapshots the live `soft_key_assignments` into the active page, flips `active_page ^= 1`, writes the incoming page into `0xFF8CEE`–`0xFF8CF0`, persists the 8-byte block to FRAM `0x5807`–`0x580E`, and calls stock `fram_save_setting_16e` (`0x002736`) and `fram_save_setting_170` (`0x002744`) so stock FRAM stays in sync across cold boots.
- During `[F]`-hold preview (`≥ 250 ms`), `f_preview[1]` rewrites the 4th soft-key box (`payload + 118..123`) to inverted `"PG2"` or `"PG1"`.

In RadioSim with stock PANEL 01-01, identical assignments on both pages gave identical 160×48 images on 0.1. On 0.2 only the digit changed (12 pixels). Restarting on `P2` reproduced the same screen. The [acceptance tests](test_acceptance.py) check both the minimal stack and the nine MAIN patches selected on the bench, rebuilt with current sources.

### Resource footprint

| Resource | Usage | Notes |
| --- | --- | --- |
| `key-bus` pointer slots | `f_chord[4]` (`0x40210`) + `f_preview[1]` (`0x40284`) — 2 × 4 B | Leaves plain `[CLAR]` untouched. |
| MAIN call site | `0x022F42` (4 B) | Wrap the first label formatter (`0x0230FE`). |
| MAIN flash cave | `0x40D00`–`0x40F27` (552 B) | High erased arena. |
| MAIN scratch RAM | `0xFF900C`–`0xFF9015` (10 B) | 2 B cache magic (`'PG'`) + 8 B FRAM mirror. |
| External SPI FRAM | `0x5807`–`0x580E` (8 B) | Magic `'P'` (`0x50`) + active page (`0`/`1`) + 3 B Page 0 + 3 B Page 1. |

### Build & verify

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator), run `mise -E h8 run verify-all softkey-pages` from the repo root. See [private builds](../../CONTRIBUTING.md#build-one-patch) and [the bench card](bench-card.md).
