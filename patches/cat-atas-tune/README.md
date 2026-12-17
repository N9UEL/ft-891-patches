# CAT ATAS-120A tune (`cat-atas-tune`)

Start an ATAS-120A tune from a computer, the same way the front-panel
**TNR** function does. On stock firmware, with Menu **16-15 TUNER SELECT =
ATAS**, every CAT `AC` command answers `?;`, so the Tune button in Hamlib
(WSJT-X, rigctl) or flrig does nothing ([Hamlib #2079](https://github.com/Hamlib/Hamlib/issues/2079)).

> **Simulator only.** Tested on MAIN `01-10` and PANEL `01-01` in RadioSim
> with the virtual ATAS-120A. We haven't tried the patch on a physical
> FT-891 and ATAS-120A. **A CAT start transmits**: the stock tuning
> sequence keys a reduced-power carrier into the antenna.

## Commands with Menu 16-15 = ATAS

| Request | Result |
| --- | --- |
| `AC023;` | Start a tune. This is the FT-710's ATAS tuning-start form. |
| `AC002;` or `AC012;` | Start a tune. Hamlib and flrig send these to an FT-891. |
| `AC020;` or `AC000;` | Abort a running tune through the stock TNR abort. With nothing running it changes nothing. |
| `AC;` | `AC023;` while a tune is queued or running, otherwise `AC020;`. |
| `AC021;`, `AC022;` | `?;`. Manual UP/DOWN isn't available over CAT. |

- **Same tune as TNR:** a start queues the same stock request as a TNR
  press, so the stock sequencer does the work: motor control, 10 W cap,
  overcurrent stop, cooldown and saving the tuned frequency.
- **Already tuned:** if this frequency was already tuned, stock finishes
  immediately without transmitting, as TNR does.
- **ATAS Tune:** with [ATAS Tune](../atas-tune/README.md) installed, its
  slower landing and stop target apply to CAT starts too.
- **Replies:** like stock, a write that's accepted sends no reply.
- **Refusals:** a start gets `?;` while the radio is transmitting or
  sequencing TX, during cooldown after an abort, during a manual jog or in
  service alignment. A start while one is already queued or running
  changes nothing. The first digit is ignored, as in stock.

## Other tuner selections

With Menu 16-15 set to anything other than ATAS (OFF, EXTERNAL, LAMP),
every `AC` request goes to the stock handler unchanged. That includes the
FT-710 forms: stock reads only the last digit, so with an FC-50 `AC020;`,
`AC021;` and `AC022;` mean tuner off, on and tune. An FT-710-style client
talking to an FT-891 set up for an FC-50 operates the FC-50.

## Before a bench trial

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator),
run `mise -E h8 run verify-all cat-atas-tune` from the repo root. The
[bench card](bench-card.md) separates the dummy-load checks from motor
operation on a real antenna.

## What the tests cover

- **Every request shape.** [`test_host.c`](test_host.c) checks the C model
  and generates [`test_vectors.s`](test_vectors.s). The H8SX harness runs the
  patch on all 729,000 combinations of tuner selection, length, P2, P3 and
  ATAS, jog, alignment and TX state, and compares each block against the
  model. After a model change, regenerate the file with `--emit` (see
  `test_host.c`).
- **Real firmware in RadioSim.** Stock replies for every other tuner
  selection are pinned and must stay identical. A CAT-started tune must match
  a TNR tune step for step. An abort while transmitting must drop the
  carrier within 30 ms. Mic, data and CAT PTT refuse a start. Split tunes
  the TX VFO. Overcurrent and power loss mid-tune recover. The patch also
  stacks with ATAS Tune and Menu Favorites.
- **Real Hamlib.** When `rigctl` is installed, model 1036 drives the
  simulator over a pseudo-terminal: on stock, Tune does nothing (#2079);
  with the patch, it starts the tune, and `U TUNER 0` stops it.

## How it works

The patch replaces one pointer, `cat_handler_table[1]` (`0x0193B8`). Stock
points it at `cat_cmd_ac` (`0x01990E`), which only drives an external
tuner: every write first checks that Menu 16-15 is EXTERNAL.

- **Selection check:** the new handler checks `atas_get_tuner_select`
  (`0x01DF98`). For anything but ATAS it jumps to `0x01990E` with the
  parameter length and stack untouched.
- **Start:** calls `atas_tune_key_toggle` (`0x01DF56`), the routine behind a
  TNR press, after checking the manual-jog flag (`0xFF2055` bit 7), the
  ATAS state (`0xFF8B7F`), alignment (`0xFF2023` bit 7) and the TX/RX
  sequencer (`0xFF23FC`).
- **Abort:** jumps to `0x01E2D8`, the TNR abort without the error beep.
- **CAT source:** the stock dispatcher marks the request as coming from CAT,
  so nothing beeps.

## Allocations

- **Requires:** nothing.
- **MAIN flash cave:** `0x4E200` (200 B)
- **MAIN pointer:** `0x0193B8` (`cat_handler_table[1]`, stock value `0x0001990E`)
- **MAIN RAM / FRAM:** none
