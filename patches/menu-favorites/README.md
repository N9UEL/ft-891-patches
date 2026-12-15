# Customizable Menu & F-LIST Favorites (`menu-favorites`)

Adds **three on-radio programmable shortcut slots** on **`[F]` + `[A]`**, **`[F]` + `[B]`**, and **`[F]` + `[C]`** that can jump directly to **any numbered Menu item (`01-01`–`18-03`)** or trigger **non-momentary `F-LIST` functions** — without sacrificing your normal `[A]`/`[B]`/`[C]` soft keys or touching `[CLAR]`.

![FT-891 160x48 LCD mockup showing normal RX screen vs holding [F] for at least 250 ms to reveal inverted KEY, PWR, BFO favorite labels on [A], [B], [C]](../../docs/mockups/menu-favorites.png)

*(Mockup highlights the Shift-layer favorite boxes in red for clarity; they render as inverted monochrome black boxes on the actual 160×48 LCD.)*

> **1.1 is simulator-only.** It moves the live RX editor display to the shared
> Display Bus without changing controls or settings. The observations below
> do not qualify 1.1 on a radio.
>
> **Partial radio check.** On [one MAIN + PANEL build, `0CC-000QC7`](../../docs/bench-2026-12-12.md#paired-main-and-panel), the operator recalled three custom Shift favorites, adjusted HF power with MULTI and changed SSB BFO. This was before 0.5, not a test of KEYER TYPE or the new HF AM and 50 MHz rows. The exact files are unknown.
>
> **0.5 remains simulator-only (`cpu`).** Previous partial radio check on [2026-12-12, MAIN build `0CC-000QW3`](../../docs/bench-2026-12-12.md) (v0.2, `8b090ed69976…` only). The operator assigned and recalled one numbered item. That version highlighted the row, even for power ([#71](https://github.com/rwjblue/ft-891-patches/issues/71), [#72](https://github.com/rwjblue/ft-891-patches/issues/72)). See the [open bench checks](bench-card.md).

## How to use it

### Recalling a favorite (from the normal operating screen)

1. **Hold `[F]`** — after ~250 ms, `[A]`, `[B]`, and `[C]` flip to **inverted 3-character labels** showing what each slot is bound to (for example, `KEY`, `PWR`, `BFO`, or stock `F-LIST` names like `WDH`, `MTR`, `NAR`).
2. **Tap `[A]`, `[B]`, or `[C]`** while still holding `[F]` (before the 2-second Menu hold expires):
   - **`04-01 KEYER TYPE` (`KEY`) or `11-07 SSB BFO` (`BFO`):** Release F and turn MULTI to change the displayed choice. SSB BFO is global, not per VFO.
   - **Power (`16-01` through `16-06`):** Release F. Check the name and watts, then turn MULTI immediately. No initial push.
   - **Other numbered Menu items:** Plays the confirmation beep and jumps straight into the numbered Menu with that item highlighted at the top. Push **MULTI** to edit, rotate to change, push **MULTI** to save, and tap **`[F]`** to return to the operating screen.
   - **`F-LIST` function (`TNR`, `VOX`, `MON`, `SPL`, `NAR`, `WDH`, `MTR`, `SCP`, `SFT`, `DNR`, `NB`, `SPD`, `ZIN`, etc.):** Runs the function directly without disturbing your `[A]`/`[B]`/`[C]` soft keys. Toggle items act immediately; adjustable items pop up their live overlay and focus the **MULTI** knob.
3. Want to peek without running anything? Just release **`[F]`** before 2.0 s and the screen quietly returns to normal.

### Editing on the RX screen

All three defaults now stay on the operating screen. The same editor works on either page when a supported item is assigned to a plain [soft key](../softkey-pages/README.md). To browse instead, hold F for two seconds.

- **KEYER TYPE:** Turn through the six stock choices. Opening or dismissing leaves the keyer's dot/dash memory alone. Turning uses the usual Menu latch handling.
- **SSB BFO:** Choose USB, LSB or AUTO. A fixed choice applies across bands and VFOs. Restore AUTO to return to automatic sideband selection.
- **Power:** The two lines show the **bound setting**, not measured output or necessarily the current mode's power. For example, in SSB you can adjust `16-03` (HF CW/FM/data) without changing `16-01` (HF SSB). The same applies to AM and 50 MHz. Wait for the named box before turning. If a stock popup takes the F tap, close it and try again.

| Menu | Preview | RX box | Stored setting |
| --- | --- | --- | --- |
| 16-01 | PWR | HF SSB PWR | HF SSB |
| 16-02 | AMP | HF AM PWR | HF AM |
| 16-03 | HFP | HF PWR | HF CW/FM/RTTY/data |
| 16-04 | 6SP | 50M SSB PWR | 50 MHz SSB |
| 16-05 | 6AP | 50M AM PWR | 50 MHz AM |
| 16-06 | 6PW | 50M PWR | 50 MHz CW/FM/RTTY/data |

Opening the box does not change the setting. Each turn uses the stock editor and saves changes immediately. Tap MULTI or F to dismiss, or wait about three seconds after the last turn. Dismissal **doesn't undo** a change. Other keys cancel the box and behave normally. TX cancels it; returning to RX does not rearm it. Once closed, MULTI follows its usual focus or dial binding.

On the 160×48 stock PANEL in RadioSim, F+A showed `KEYER TYPE` above `ELEKEY-B` and F+C showed `SSB BFO` above `AUTO`. One click down changed those values to `ELEKEY-A` and `LSB` respectively. The default B shortcut showed `HF SSB PWR` above `50W`, then `49W` after one click down. From 7 MHz SSB, recalling 16-05 showed `50M AM PWR` above `25W`. One click down showed `24W` and left HF SSB at 50 W. In this simulation AM stopped at 40 W, other slots at 50 W, and all six at 5 W on the low end. The radio’s stock editor decides the limits, not the patch. With `16-03` on Shift+A, three clicks down left SSB at 50 W and gave 47 W in CW after restart. The full MAIN test includes filled `build-version` slots and `panel-relay`; it doesn't reproduce either radio trial.

### First-boot defaults

If external FRAM (`0x5800`) has not been initialized yet, the defaults below live in RAM. Only an explicit assignment writes the four-byte record:

| Shortcut | Slot | Default binding | Shift preview label |
| --- | :---: | --- | :---: |
| **`[F]` + `[A]`** | 0 | `04-01 KEYER TYPE` | `KEY` |
| **`[F]` + `[B]`** | 1 | `16-01 HF SSB PWR` | `PWR` |
| **`[F]` + `[C]`** | 2 | `11-07 SSB BFO` | `BFO` |

### Rebinding any slot on the radio (no PC needed)

- **Bind any numbered Menu item:** Long-hold **`[F]`** (2 s) to open the numbered Menu, scroll to any item (`01-01`–`18-03`) in browse mode (edit box off), and **hold `[A]`, `[B]`, or `[C]` for ~1 second** until the confirmation beep plays. A brief tap never changes a Shift favorite. With `softkey-pages` 0.3 it previews a plain-key assignment.
- **Bind an `F-LIST` function:** Short-tap **`[F]`** to open **`F-LIST`**, highlight a supported function, and promptly press **`[F]` + `[A]` / `[B]` / `[C]`** until the confirmation beep plays (`F-LIST` closes automatically). Inside `F-LIST`, `[F]` still has the stock 1.0 s long-hold threshold. Stock long-hold `[A]`/`[B]`/`[C]` inside `F-LIST` still assigns normal soft keys as usual.
- All three bindings persist in external SPI FRAM across power cycles.

### Shift-layer label reference

Favorites ignore Shift chords during TX. `MOX`, `TXW` and manual ATAS up/down need a matching key release, so binding or recalling them gives an error beep. Rebind any old slots for these functions. MULTI follows the recalled function’s toast or DSP bar (`WDH`, `SFT`, `NCH`, `CNT`).

Every one of the 159 numbered Menu items has a **globally unique 3-character mnemonic** that never collides with any `F-LIST` label or `softkey-pages` (`PG1`/`PG2`). See [`menu-abbreviations.md`](menu-abbreviations.md) for the complete lookup table.

## Stacking & compatibility

- **Target:** MAIN `01-10` only (no PANEL or DSP patch).
- **Requires:** [`key-bus`](../key-bus/README.md) and [`display-bus`](../display-bus/README.md) 0.1. Build from stock with both providers; do not overlay 1.0 or older.
- **Conflicts:** None.
- **Stacks cleanly with:** [`softkey-pages`](../softkey-pages/README.md), [`idle-multi`](../idle-multi/README.md), [`dual-tx-meter`](../dual-tx-meter/README.md), [`band-filters`](../band-filters/README.md), and published `891flash` mods (`voltmeter`, `bandupdown`, `modekeys`, `quickdial_fine`, `waitdefer`, `ifshift_preserve`, `scope`).

## Technical details

### FRAM encoding & label codegen

- **FRAM (`0x5800`–`0x5803`, 4 B):** `0x5800` = magic `'F'` (`0x46`), `0x5801`–`0x5803` = slots A/B/C. Byte values `0x00`–`0x9E` select numbered Menu indices `0..158`; `0xC0`–`0xEA` select `F-LIST` function IDs `0..42`.
- **Single-source-of-truth labels:** [`shift-labels.toml`](shift-labels.toml) defines all 159 menu mnemonics and 44 `F-LIST` labels; `mise run gen-menu-labels` (`tools/gen_menu_labels.py`) generates `menu_abbr_table.s` (478 B `.rodata` linked directly into the cave), `menu_abbr_table.h`, and [`menu-abbreviations.md`](menu-abbreviations.md), and CI verifies uniqueness and exact file sync.
- **Preview hook:** Registers in `key-bus` `f_preview[0]` (`0x40280`), writing inverted stock 6-byte soft-key labels (`length | 0x80` + ASCII) into `op_softkey_0..2` (`payload + 100..117`) while `[F]` is held ≥ 250 ms.

### Live Menu dispatch

`live.s` intercepts rotation before `idle-multi`. Only a live RX focus for `0x0C`, `0x62` or `0x84`–`0x89` can step the stock editor. Stage the stock 15-byte formatted value in the 28-byte box, then copy at most 14 characters to the second line. Only power gets a W suffix. Restore the Menu cursor before saving. The 10 ms tick cancels private focus without extending a stock timer. The outgoing operating-frame comparison sees the completed two-row box, including the PANEL enable flag. No synthetic F-LIST IDs.

Optional MAIN interface: check `FPW1` at `0x43FFC` before calling `0x44000` with a validated numbered index in r0l from a normal RX gesture. Clobbers er0–er3. The caller handles the key event and beep.

### Resource footprint

| Resource | Usage | Notes |
| --- | --- | --- |
| `key-bus` pointer slots | `press`/`short_release`/`long_hold`/`multi_press`/`f_chord` keys `2` (`[A]`), `3` (`[B]`), `5` (`[C]`) + `f_preview[0]` and `modal_key[2]` — 17 × 4 B | No CLAR or MULTI table slots. |
| MAIN hooks | `0x00B940`, `0x02A940` | Encoder route and tick. Display Bus slot 0 (`0x44300`) supplies the live toast. |
| MAIN flash cave | `0x40600`–`0x40B7B`, `0x43FFC`–`0x44273` (2036 B total) | High erased arena. |
| MAIN scratch RAM | `0xFF9000`–`0xFF9005`, `0xFF9060`–`0xFF9063` (10 B) | Cache magic, FRAM mirror, live focus and countdown. |
| External SPI FRAM | `0x5800`–`0x5803` (4 B) | Magic `'F'` + 3 slot bytes. |

### Build & verify

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator), run `mise -E h8 run verify-all menu-favorites` from the repo root. See [private builds](../../CONTRIBUTING.md#build-one-patch) and [the bench card](bench-card.md).
