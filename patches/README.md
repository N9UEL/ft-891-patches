# Which patch changes what?

These are [simulator-tested prototypes](../README.md), not a list of
hardware approvals. Each guide describes the intended behavior and its
evidence. Try the [browser simulator](https://ft891.n1rwj.com/simulator.html)
with your own stock update before considering hardware. For patches already
bundled with the updater, see the [891flash catalog](https://github.com/fventuri/891flash/tree/main/patches).

## Hardware status

**No local bench card is complete.** Two December 12 trials cover different
builds. Simulator tests describe the files tested, not what a radio has installed.

### MAIN + PANEL · `0CC-000QC7`

[One operator reported](../docs/bench-2026-12-12.md#paired-main-and-panel) that holding BAND opened MODE SELECT,
CW width returned on screen after switching to SSB and back, and Menu 14-01
listed six Quick Dial choices. Shift favorites, HF power and SSB BFO edits, page
switching and the P1/P2 indicator worked. The operator saw the build code
in Menu 18-01 and reported working voltage and dual TX displays.

This is evidence of behavior, **not an exact file match**. No meter calibration,
RF or DSP measurement, or full PANEL readback. The new Menu Favorites 0.5
power rows and DATA width weren't tested. Idle MULTI wasn't selected.

### MAIN only · `0CC-000QW3`

[Exact file hashes](../docs/bench-2026-12-12.md#public-patch-files) for the earlier
trial with stock PANEL and DSP, no TX. The table below applies only to those
digests, not to later files with the same version.

| Result | Scope |
| --- | --- |
| Partial | `key-bus` Shift preview and shortcuts; `menu-favorites` numbered assignment and recall; `softkey-pages` toggle and labels; `band-filters` CW DNR and WIDTH recall on 20/40 m across band changes and restart. |
| Suspected problem | `idle-multi`: beep and lost preview; no visible WDH response. Value changes unknown ([#70](https://github.com/rwjblue/ft-891-patches/issues/70)). |
| Known regression | Community `bandupdown` `885aa0c5…`: quick stepping worked but a two-second hold stepped up on release instead of opening MODE SELECT ([#73](https://github.com/rwjblue/ft-891-patches/issues/73)). |
| No functional test here | `data-wide-default` not exercised; `dual-tx-meter` and `voltmeter` MAIN only. |
| Not installed | `profiles`, `quick-tune`, `atas-tune`, `build-version`. |

## Get to a control faster

- [Key bus](key-bus/README.md) gives the **F** key a shift layer. Tap for
  F-LIST, hold briefly to preview shortcuts or hold for two seconds for Menu.
  The other shortcuts below use this common handler.
- [Favorites](menu-favorites/README.md) recalls three Menu or F-LIST items
  with **F + A/B/C**. Edit KEYER TYPE, global SSB BFO and all six HF and 50 MHz
  power settings (`16-01`–`16-06`) directly on RX.
  Turn MULTI to adjust and save. [Soft-key pages](softkey-pages/README.md) uses
  **F + CLAR** to switch between two sets of soft keys. **P1/P2** on the left
  shows the current page; **PG1/PG2** over CLAR previews the destination.
  In Menu browse, tap A/B/C, check the page and tap the same key again to
  assign a numbered item. A long hold still assigns the Shift favorite.
  Choose pages **or** the community per-mode keys, not both.
- [Idle MULTI](idle-multi/README.md) gives the knob two assignments, plain
  and with **F** held. [Profiles](profiles/README.md) opens four settings
  slots with **F + QMB**. A profile is not a full settings backup.

## Change what the radio remembers or shows

- [Band filters](band-filters/README.md) keeps filter and Clarifier settings
  across band changes and VFO swaps. Check XIT before transmitting and
  restore stock before service alignment. Don't combine with IF-SHIFT Preserve.
- [DATA wide default](data-wide-default/README.md) changes the normal DATA
  default from 500 to 3000 Hz without changing the 300 Hz narrow default.
- [Dual TX meters](dual-tx-meter/README.md) puts two readings on the display
  when transmitting. It changes **both MAIN and PANEL**.
- [Build version](build-version/README.md) lets a builder identify a mod
  selection on MAIN. Keep the manifest; a short code isn't a backup.

## Transmit and antenna experiments

- [Quick Tune](quick-tune/README.md) requests a timed CW tuning carrier with
  **F + A/B**. Test peak power and cancellation separately into a rated load.
- [ATAS tuning](atas-tune/README.md) changes motor control and lets you
  select a stop target with **F + V/M**. A virtual antenna cannot validate
  your installation. Follow the [separate bench prerequisites](../README.md#before-a-bench-trial).

## Separate MAIN experiment

[Buffered PANEL relay](panel-relay/README.md) changes only MAIN's PANEL
update-mode forwarding. Separate source here, outside the bench kit and
recommended stacks. [Study #244](https://github.com/rwjblue/ft-891-firmware-study/issues/244)
covers automatic inclusion in otherwise modified web MAIN builds. Simulator
evidence only, not qualification for full PANEL readback.

## Stacking reference

Each ID links to its build spec; **test** links to its hardware checklist.
The byte counts are declared flash **cave** space (not in-place writes,
hooks or shared slots), MAIN scratch RAM and persistent FRAM. Zero cave
bytes doesn't mean zero firmware changes. A dash means no dependency or
conflict is declared, not that every combination has been tested.

<!-- catalog:start -->

| Patch | Board: cave bytes | RAM | FRAM | Requires | Conflicts |
| --- | --- | ---: | ---: | --- | --- |
| [`atas-tune`](atas-tune/patch.toml) · [test](atas-tune/bench-card.md) | MAIN: 1464 | 10 | 2 | key-bus | — |
| [`band-filters`](band-filters/patch.toml) · [test](band-filters/bench-card.md) | MAIN: 0 | 0 | 0 | — | ifshift_preserve |
| [`build-version`](build-version/patch.toml) · [test](build-version/bench-card.md) | MAIN: 376 | 0 | 0 | — | — |
| [`data-wide-default`](data-wide-default/patch.toml) · [test](data-wide-default/bench-card.md) | MAIN: 0 | 0 | 0 | — | — |
| [`dual-tx-meter`](dual-tx-meter/patch.toml) · [test](dual-tx-meter/bench-card.md) | MAIN: 148, PANEL: 200 | 0 | 0 | — | — |
| [`idle-multi`](idle-multi/patch.toml) · [test](idle-multi/bench-card.md) | MAIN: 1628 | 7 | 3 | key-bus | — |
| [`key-bus`](key-bus/patch.toml) · [test](key-bus/bench-card.md) | MAIN: 1012 | 1 | 0 | — | — |
| [`menu-favorites`](menu-favorites/patch.toml) · [test](menu-favorites/bench-card.md) | MAIN: 2036 | 10 | 4 | key-bus | — |
| [`panel-relay`](panel-relay/patch.toml) · [test](panel-relay/bench-card.md) | MAIN: 258 | 0 | 0 | — | — |
| [`profiles`](profiles/patch.toml) · [test](profiles/bench-card.md) | MAIN: 1660 | 7 | 848 | key-bus | — |
| [`quick-tune`](quick-tune/patch.toml) · [test](quick-tune/bench-card.md) | MAIN: 764 | 6 | 0 | key-bus | — |
| [`softkey-pages`](softkey-pages/patch.toml) · [test](softkey-pages/bench-card.md) | MAIN: 2304 | 41 | 32 | key-bus | modekeys |

<!-- catalog:end -->
