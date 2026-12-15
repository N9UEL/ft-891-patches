# SWR replay · wide trace

**Simulator prototype for [#101](https://github.com/rwjblue/ft-891-patches/issues/101).**
There is no stock caller, trigger, key assignment or install procedure.
The simulator calls a PANEL drawing routine directly. It does not tune,
transmit, read detectors, drive accessories, flush the LCD or save settings.
[The F-LIST page proposal](https://github.com/rwjblue/ft-891-patches/issues/106)
is separate.

![Synthetic 200 kHz sweep: indicated minimum 1.2 at 14.130 MHz, cursor 1.9 at 14.200 MHz](../../docs/mockups/swr-replay.png)

The LCD pixels above come from the H8SX renderer. The surrounding caption
and legend are not part of the 160 × 48 screen. The sample grid is fixed:
41 points from 14.050 to 14.250 MHz, 5 kHz apart. This is **not** a proposed
transmit range. The values say nothing about resonance or antenna efficiency.

The [RadioSim test subscriber](../../tests/acceptance/swr-session/session.s)
exercises the MAIN half separately. Select SWEEP in MODS to lease 44 bytes
and replay one fixed point every eight lifecycle ticks. MULTI again or
leaving the grid discards the record; results expire after 800 ticks from
start, even if complete. A busy workspace refuses the request. This test
runs only in memory (acceptance filter `test_swr_session`); it doesn’t
connect the record to PANEL yet.

## Direct-call contract

[render.s](render.s) takes two non-overlapping buffers. ER0 points to a
word-aligned, writable 960-byte framebuffer in PANEL page order (six pages,
160 columns each, least significant bit at the top). ER1 points to the
44-byte record below. ER4–ER6 are preserved. ER0–ER3 and CCR are scratch.
The caller must supply both complete buffers. No state persists across calls.

| Offset | Contents |
| --- | --- |
| 0–40 | Indicated SWR in tenths, 10–99. Everything else is a gap. |
| 41 | Number of filled slots, including gaps. 0–40 shows progress, 41 allows inspection, larger values invalidate the record. |
| 42 | Cursor index 0–40, or outside that range to hide it. |
| 43 | Synthetic tuner path: 1 bypassed, 2 in line, otherwise unknown. |

The host fixture helper [replay.h](replay.h) rejects invalid readings before
narrowing to a byte. An invalid point takes up its original slot. The graph
never connects across it. A completed record with missing slots shows GAP;
otherwise TIE indicates equal minima. The first lowest valid sample wins.
The bottom triangle marks it; the top triangle follows the cursor, even over
a gap (---). Axis limits are 1–3, 1–5 or 1–11. The dotted reference follows
the middle label. Ratios come from the record, not rounded pixel heights.

## Budget and limits

- PANEL 01-01: 1,468 bytes at [0x10200, 0x107bc), including original glyphs
  and scales. No hook, MAIN code, allocated scratch RAM or FRAM. The deepest
  call uses 40 stack bytes plus the caller's 4-byte return address, excluding
  interrupts. The caller provides the 44-byte record and display buffer.
- This is not yet a MAIN-to-PANEL protocol. A future caller would have to
  own input, restore the normal display, give warnings priority and discard
  unfinished results on interruptions. No stock scope data is repurposed.
- There is no RF timing or power setting here. A numerical SWR meter update
  does not prove a fresh, settled measurement at a particular frequency.
  See the [meter study](https://github.com/rwjblue/ft-891-firmware-study/blob/8af62dd2208a4d6f9a85734a7be5b0ed7373dd40/docs/studies/tx-meters.md).

See [simulator checks](bench-card.md) for what has and hasn't been tested.
