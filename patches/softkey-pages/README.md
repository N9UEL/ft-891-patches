# Two-Page Soft-Key Toggle (`softkey-pages`)

Doubles your front-panel `[A]`/`[B]`/`[C]` soft keys from **3 to 6** by letting **`[F]` + `[CLAR]`** flip between two independent customizable pages — while leaving plain **`[CLAR]`** available on the operating screen for RIT/XIT (`05-18 CLAR SELECT`) and Menu default-reset.

![FT-891 160x48 LCD mockup showing Page 1 soft keys, holding [F] to preview PG2 above [CLAR], and the toggled Page 2 soft keys WDH DNR MON](../../docs/mockups/softkey-pages.png)

*Original 0.1 mockup. The red highlights are for illustration. Version 0.2 also shows the current page on the left.*

> **Partial radio check.** On [one MAIN + PANEL build, `0CC-000QC7`](../../docs/bench-2026-12-12.md#paired-main-and-panel), the operator assigned a numbered Menu item to a plain P1 key. The indicator followed page changes and showed P2 again after restart. That doesn't identify the exact 0.3 file or verify all six assignments.
>
> **Simulator-tested (`cpu`).** Partial radio check on [2026-12-12, MAIN build `0CC-000QW3`](../../docs/bench-2026-12-12.md) (v0.1, `7e9b167fc18b…` only). F + CLAR changed the A/B/C labels. The double beep initially sounded like cancellation ([#69](https://github.com/rwjblue/ft-891-patches/issues/69)). That earlier trial did not cover rebinding or persistence. See the [open bench checks](bench-card.md).

## How to use it

- **Which page am I on?** Look for **`P1`** or **`P2`** on the left of the normal RX screen, usually just above the soft keys. The badge stays put while you preview the other page. Stock indicators take priority: if all five left slots are busy, there is no badge. You can still hold `[F]` briefly to see the **other** page above `[CLAR]`.
- **Flip between Page 1 and Page 2:** From the normal receive operating screen (no menu, pop-up, or list open), **hold `[F]`** and **tap `[CLAR]`**.
  - After holding `[F]` for ~250 ms, the 4th bottom box (`CLA`, directly above `[CLAR]`) flips to an inverted **`PG2`** (while on Page 1) or **`PG1`** (while on Page 2) so you can see which page you are switching to.
  - Tapping `[CLAR]` plays the confirmation beep and swaps both the `[A]`/`[B]`/`[C]` labels and their button actions immediately.
- **First-boot defaults:**
  - **Page 1** is seeded automatically from whatever `[A]`/`[B]`/`[C]` soft keys you already have configured on your radio (so nothing is overwritten).
  - **Page 2** starts with **`WDH`**, **`DNR`**, **`MON`**.
- **Set or restore an F-LIST key:** Use the normal stock **`F-LIST`** gesture (short-tap `[F]`, highlight any function, long-hold `[A]`, `[B]`, or `[C]`) on whichever page is active. Whenever you flip pages, `softkey-pages` snapshots your current `[A]`/`[B]`/`[C]` assignments into the departing page, loads the incoming page, and saves both pages to FRAM so they survive power cycles.
- **Assign MODS or a tool (1.1, simulator only):** On [MODS](../function-pages/README.md#assign-mods-or-a-tool-to-a-plain-key), highlight **QTUNE** or **SWEEP** and hold a letter. To bind the page instead, tap **CLAR** first. Check the bank and `SAVED` or `DENIED` in the heading. A fresh press on RX can transmit immediately for QTUNE or start a single pass for SWEEP. MODS itself only opens the grid. Replace one of these just like a numbered key.
- **Elsewhere:** Quick-tapping `[CLAR]` still toggles RIT/XIT on the operating screen, and pressing `[CLAR]` while editing a Menu item still resets it to default.

### Example: plain A for HF PWR, Shift A for KEYER TYPE

1. In RX, switch to **P1**. Hold F for two seconds to open Menu. Highlight **16-03 HF PWR** without entering edit mode. A brief `P1 TAP ABC` hint replaces the group name once per visit.
2. **Tap A briefly.** Check `P1 A? A=OK` in the header. The row number, name and value stay visible. Nothing is saved yet. Wrong page? Leave Menu and switch pages. Changing rows or waiting about 2.5 seconds also cancels. Another letter asks about that key instead.
3. **Tap A again** while that question is visible. Look for `P1 A SAVED`. Give the prompt at least a quarter second; don't double-click or hold. Leave Menu with F. A now reads **HFP**. Repeat for any of the six keys.
4. **Tap A on RX.** With [`menu-favorites` 0.5](../menu-favorites/README.md), check the named watt setting, then turn MULTI. Each change saves; press MULTI or F to dismiss. This edits the bound HF or 50 MHz setting (`16-01`–`16-06`), not necessarily the current band or mode. `04-01` and `11-07` also show live choices (keyer type and global SSB BFO). Other rows, or any row without the live handler, open highlighted. No action or setting change just from assigning or recalling a numbered item.
5. **F + A** is still the shared favorite (default `KEY`). **Holding** A on a Menu row for about one second changes that Shift favorite when installed, not plain A. **F + CLAR** switches to P2, where A is still `WDH` by default.

To undo a numbered key, open F-LIST on that page and hold the same key on the desired function. Even reassigning the original function removes the numbered shortcut. See the [mnemonics](../menu-favorites/menu-abbreviations.md). No `menu-favorites` dependency is required to assign keys or open rows.

### Configure either page over CAT

Use **Soft-key pages 1.3** with **[Menu Favorites 1.7](../menu-favorites/README.md#changing-a-favorite-over-cat)**,
Key Bus and Display Bus, built together from stock MAIN. Simulator only.
The panel still works without Favorites, but there's no FK handler then.
Version 1.2 with Favorites 1.4 introduced `PAGES` for stock functions and
numbered Menus. Discover the layout on every connection;
never guess from a build code or from the current labels.

On idle receive with no keys held, popups or TX Watch, use an exclusive
connection. Require `AI;` → `AI0;`. Send one command at a time. For example,
replace the default MON on **P2C** with **16-03 HF PWR** while still on P1:

| Request | Reply |
| --- | --- |
| `FK01C,00;` | `FK01C,00,FAV,007,01;` |
| `FK01C,01;` | `FK01C,01,PAGES,03F,02;` |
| `FK01C,02;` | `FK01C,02,END;` |
| `FK01Q,PAGES,P2C,MENU:1603;` | `FK01Q,PAGES,P2C,MENU:1603,Y;` |
| `FK01R,PAGES,P2C;` | `FK01V,PAGES,P2C,FUNC:03;` |
| **After confirmation:** `FK01W,PAGES,P2C,MENU:1603;` | `FK01V,PAGES,P2C,MENU:1603;` |
| `FK01R,PAGES,P2C;` | `FK01V,PAGES,P2C,MENU:1603;` |

The active page, power settings and F+C stay put. Switch to P2 to see HFP.
To restore MON, use `FUNC:03` in the same sequence. Skip unchanged writes.
Stop on errors, timeouts or unexpected replies. After an uncertain write,
rediscover and read again, **don't retry** or assume a rollback.

- `03F` covers **P1A P1B P1C P2A P2B P2C** in that order. Choose any of the
  [159 Menu items or 43 F-LIST functions](https://github.com/rwjblue/ft-891-firmware-study/blob/79f901ae7c87b73ec0769c35ed4bae41cf5d0cc8/docs/configuration-presets.md#actions).
  Assignment doesn't run anything. Check labels before use: some keys can transmit.
- Read an existing MODS shortcut by permanent ID, even if the tool is now
  unavailable (`N/A`). A known ID on read isn't permission to assign it.
- An unknown or damaged `M` record returns `SAVE` on read, not the hidden
  function. Stop a preset apply there. A deliberate replacement with a valid
  Menu or function can still clear it. For an invalid `K`, both the panel
  and FK fall back to the stock function. Reads never repair FRAM.

### Assign MODS and tools over CAT

With [Function Pages 0.5](../function-pages/README.md) and at least one
installed tool, use `A` to see the dynamic choices for a slot. For example,
with Quick Tune and Profiles, browse **P2B** while P1 stays visible:

| Request | Reply |
| --- | --- |
| `FK01A,PAGES,P2B,000;` | `FK01A,PAGES,P2B,000,PAGE:MODS,Y,001;` |
| `FK01A,PAGES,P2B,001;` | `FK01A,PAGES,P2B,001,TOOL:QTUNE,Y,002;` |
| `FK01A,PAGES,P2B,002;` | `FK01A,PAGES,P2B,002,TOOL:PROFL,N,003;` |
| `FK01A,PAGES,P2B,003;` | `FK01A,PAGES,P2B,003,END;` |
| `FK01Q,PAGES,P2B,PAGE:MODS;` | `FK01Q,PAGES,P2B,PAGE:MODS,Y;` |
| `FK01R,PAGES,P2B;` | `FK01V,PAGES,P2B,FUNC:15;` |
| **After confirmation:** `FK01W,PAGES,P2B,PAGE:MODS;` | `FK01V,PAGES,P2B,PAGE:MODS;` |
| `FK01R,PAGES,P2B;` | `FK01V,PAGES,P2B,PAGE:MODS;` |

Start at `000` and follow each next cursor to `END`. Never infer the ID from
its position or display label. **`Y` means assignable, not safe to run.**
`PAGE:MODS` opens the grid only. A fresh press of an assigned `TOOL:QTUNE`
can transmit immediately; `TOOL:SWEEP` can request a sweep. `TOOL:PROFL` and
`TOOL:PLOT` appear with `N` when installed. Browsing and assigning don't open
anything, run a tool or change the hidden function. The panel and CAT share
one shortcut per letter and page. Shift and the optional MULTI dials stay separate.

With older Favorites or page owners that offer only stock `PAGES` assignments,
no compatible grid or no tools, `A` ends at `000`. `Q` returns `N` and `W`
returns `VALUE` for unavailable actions, **even if already saved**. A legacy
tool without an ID can populate MODS without appearing as a separate choice.

## Stacking & compatibility

- **Target:** MAIN `01-10` only (no PANEL or DSP patch).
- **Requires:** [`key-bus`](../key-bus/README.md).
- Page changes are blocked during TX, even if `[F]` was pressed in RX. A page change closes any active DSP auxiliary bar.
- **Conflicts:** `modekeys` (upstream [`ft891_modekeys`](https://github.com/fventuri/891flash/tree/main/patch-src/modekeys) also swaps `0xFF8CEE`–`0xFF8CF0` automatically on mode changes).
- **Stacks cleanly with:** [`menu-favorites`](../menu-favorites/README.md), [`idle-multi`](../idle-multi/README.md), [`dual-tx-meter`](../dual-tx-meter/README.md), [`band-filters`](../band-filters/README.md), and published `891flash` mods (`voltmeter`, `bandupdown`, `quickdial_fine`, `waitdefer`, `ifshift_preserve`, `scope`).

## Technical details

### How it works

Two `key-bus` slots handle switching and preview. A third handles plain keys and confirmation. A separate MAIN display hook identifies the active page, even if both sets of keys are identical:

- At `0x022F42`, call the stock label formatter first. For normal RX frames (`0x20`, scope off), scan the [left status slots](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/panel.md) at payload offsets 72 down to 56. Write the two-character badge only where the visibility bit is clear. Leave the four key labels, right column and overlay fields alone.
- The first badge, preview or toggle after boot reads FRAM `0x5807`–`0x580E` into the existing cache. Invalid records initially use the live keys for `P1` and `WDH`, `DNR`, `MON` for `P2`. The stored indices remain `0` and `1`. Neither displaying nor previewing a page saves anything.
- On each `[F]` + `[CLAR]` chord, it snapshots the live `soft_key_assignments` into the active page, flips `active_page ^= 1`, writes the incoming page into `0xFF8CEE`–`0xFF8CF0`, persists the 8-byte block to FRAM `0x5807`–`0x580E`, and calls stock `fram_save_setting_16e` (`0x002736`) and `fram_save_setting_170` (`0x002744`) so stock FRAM stays in sync across cold boots.
- During `[F]`-hold preview (`≥ 250 ms`), `f_preview[1]` rewrites the 4th soft-key box (`payload + 118..123`) to inverted `"PG2"` or `"PG1"`.

- Numbered keys use six separate four-byte records at `0x5B80 + 4 × slot`, ordered P1 A/B/C then P2 A/B/C. Each holds `K`, slot (0–5), Menu index (0–158) and its bytewise complement. Invalid or misplaced records leave the stock key alone. No rewrite on boot; only an explicit bind or successful F-LIST replacement writes that record. Old builds ignore the records; returning to 0.3 can reveal them again.
- The same records can instead hold `M`, slot, permanent MODS code (`0xA0`–`0xFE`) and complement. A damaged `M` record, missing provider or ineligible code displays `N/A` and consumes the key. Lookup never repairs or invokes. Rebinding the same action skips the write. Older builds ignore `M` and can expose the underlying stock function. Replace shortcuts before downgrading: an ignored record could reappear after a later upgrade. No Favorites format change.
- The Menu header temporarily uses the selected row's ten-character group field. The second short tap must match the rendered question on the same page and row. The operating frame substitutes [the same generated abbreviations](../menu-favorites/shift-labels.toml) after all key formatters, except during the shared Shift preview. The stock IDs and knob focus aren't replaced with Menu indices. With the optional `FPW1` marker, plain recall calls the shared numbered handler. During TX a numbered key does not call the handler or the function underneath.

In RadioSim with stock PANEL 01-01, identical assignments on both pages gave identical 160×48 images on 0.1. On 0.2 only the digit changed (12 pixels). Restarting on `P2` reproduced the same screen. The [acceptance tests](test_acceptance.py) check both the minimal stack and the earlier `0CC-000QW3` MAIN selection rebuilt with current sources, not the later paired installation.

### FK owner and persistence

The [v1 handler](../menu-favorites/fk.s) owns framing, discovery, eligibility,
errors and the idle-RX gate. It requires `FKP1` at `0x461FC`, the preceding
owner pointer matching Key Bus F+CLAR, and the stock mode-task call. On a
mismatch it never calls the [page owner](fk-pages.s). A redirected mode task
excludes both `KEYS` and `PAGES`. No hybrid or per-mode routing here.

At `0x46200`, R1L names slot 0–5 and R1H holds the Menu index, `0xC0` plus
function ID, or `0xFF` for read. R0L returns the effective encoding, `0xA0`
with an ID suffix in ER2, `0xFE` busy or `0xFF` uncertain. Only this synchronous
handler calls back to `0x46000` (idle) and `0x46004` (checked stock save).
The CAT buffer tail at offsets 48–59 stages read-back. No gesture or page flip.

[Dynamic lookup](fk-actions.s) additionally requires `FKA1` at `0x46BFC`
with the same F+CLAR pointer at `0x46BF8`. Entry `0x46C00` handles `A` and
checks exact typed IDs on `Q` and **every** `W`. Only a positive check can
route a write to `0x46C04` (R1H = permanent code, R1L = slot). Never pass
these codes to the old FKP1 entry. `R` still uses its permanent ID table,
independent of the current grid. See the [manifest and grid checks](../function-pages/README.md#assignment-interface-and-configuration-handoff).

- Active IDs come from live A/B/C, **not** the last page snapshot. As with
  panel rebinding, only the stock word is saved; the next flip captures it.
  An inactive edit changes one saved byte, or initializes the eight-byte bank
  on first change. The selector doesn't move. Old valid banks need no migration.
- A Menu or MODS edit writes only that slot's four-byte override, skipping
  identical records. Verify the saved bytes and decoded code before reporting
  the effective ID.
- For a function, verify the underlying ID before clearing a `K` or `M`, even when
  the ID itself hasn't changed. Compare the cached bank and override with
  FRAM before saving, recheck idle before each save and check the saved unit
  and effective binding. A transition between two saves returns `SAVE`, not
  `BUSY`: the hidden ID may already have changed. No multi-record atomicity.

### Resource footprint

| Resource | Usage | Notes |
| --- | --- | --- |
| `key-bus` pointer slots | `f_chord[4]` (`0x40210`) + `f_preview[1]` (`0x40284`) + `modal_key[3]` (`0x402AC`) — 3 × 4 B | Operating-screen CLAR stays stock. |
| MAIN hooks | `0x022F42`, `0x022284`, `0x022402`, `0x02A93C`, `0x0055E2`, `0x005656`, `0x005684` | Badge, labels, Menu header, timer and stock assignment saves. |
| MAIN flash cave | `0x40D00`–`0x40EFF`, `0x45000`–`0x45747`, `0x45DFC`–`0x45F39`, `0x461F8`–`0x464AC`, `0x46BF8`–`0x46D8F` (3775 B code/tables + 12 B markers + 8 B owner pointers) | High erased arena. |
| MAIN scratch RAM | `0xFF900C`–`0xFF9015` and `0xFF9070`–`0xFF908E` (41 B) | Existing page cache, numbered records and prompt state. |
| External SPI FRAM | `0x5807`–`0x580E` and `0x5B80`–`0x5B97` (32 B) | Original eight-byte page bank plus six independent Menu or MODS overrides. |

### Build & verify

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator), run `mise -E h8 run verify-all softkey-pages` from the repo root. See [private builds](../../CONTRIBUTING.md#build-one-patch) and [the bench card](bench-card.md).

For the paired provider run `mise -E h8 run verify-all menu-favorites softkey-pages`
and, with private inputs, `mise -E h8 run test-acceptance softkey-pages menu-favorites function-pages -k test_fk`.
The [protocol](https://github.com/rwjblue/ft-891-firmware-study/blob/0f6151ddead0fea2de11650362de6c0d0751f483/docs/configuration-protocol.md)
and [pinned fixtures](../../tests/fixtures/fk-v1) define the wire IDs. The CPU
harness injects late busy, stale data and dropped writes. RadioSim checks
all stock IDs, panel edits, unavailable tools, unchanged neighbors and restart.
The full stock-action loop used 80 ms per exchange; shorter simulator waits
produced a partial reply at 15 ms and a stock `?;` at 30 ms. These are not
hardware timing limits.
