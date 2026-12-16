# SWR Sweep · experimental bench candidate

**SWEEP transmits automatically on 41 frequencies per pass.** This is
not a receive-only analyzer. Version 0.4 has been tested only in RadioSim.
Repeat can accumulate substantial transmit time despite the RX rests. Do
not leave SWEEP unattended or use it on-air. Never adjust or touch an
antenna during a sweep. See the [bench card](bench-card.md) for limits.

## Controls

- Open MODS with F and highlight SWEEP with MULTI. Click once for one
  left-to-right pass (RUN). Hold for about a second and release for repeat
  (RPT). Each pass returns to the exact starting frequency for an RX rest,
  then starts another pass until you stop it. A two-second hold cancels.
- With [Soft-key pages 1.1](../function-pages/README.md#assign-mods-or-a-tool-to-a-plain-key),
  hold a letter on SWEEP to bind it. After exiting, tap the letter on RX for
  **one pass**. The press arms the normal guarded scan. All keys must clear
  within about one second or the request is cancelled. Only MULTI can repeat.
- Click MULTI during a pass or its RX rest to stop and freeze the readings.
  Turn MULTI on the frozen graph (AUT) to inspect. Click to start a new pass
  or hold and release for repeat. Tap F to exit. The graph has no review timeout.
- A competing input, loss of RX or PANEL, warning, timeout or reset aborts
  repeat. It does not restart on its own. A separate stock TX source can keep
  the radio transmitting at a temporary frequency. The patch waits for RX
  before restoring and will not undo a separate VFO frequency change.

## Reading the graph

The 200 kHz span is centered on the starting frequency rounded to the nearest
kHz. The cursor advances in 5 kHz steps. On repeat, the old trace remains
ahead of the marker. Only compare completed passes. LOW is the lowest
valid indication, not a calibrated resonance measurement. Weak forward,
zero reflected, clipped forward and unstable readings can leave gaps.
If the reflected detector hits full scale during a point, SWEEP stops
and discards the trace rather than treating it as a gap. TNR ? means the
antenna path is unknown. No tuner or antenna commands.

Use the active simplex VFO (A or B) in SSB, CW, AM, FM, RTTY or DATA.
The starting RX and TX frequencies must match the VFO, with a rounded
center of 7.101–7.199 or 14.101–14.249 MHz. These are test windows, not operating
permissions. Factory checks still apply to each point. The 5 W limit is a
setting, not a measured peak. See [measurement and stopping limits](../../docs/main-buses.md#automatic-swr-sweep-in-radiosim).

A dial turn or a CW mode change can leave a frequency save pending.
On the opening press, SWEEP lets stock MAIN save the active VFO at the
original frequency before any pass. It never asks to save a sweep point.
A new pending save interrupts the pass. SPLIT, clarifier and conflicting
full saves on both VFOs still prevent startup.

## Build

Pair MAIN 01-10 with PANEL 01-01. Include Key Bus, Lifecycle Bus, Scratch
Bus, Function Pages 0.5, TX Bus 0.4,
SWR Meter and the SWR Plot Display 0.3
provider. Quick Tune is optional. Never combine with a synthetic subscriber
or overlay older provider versions. Not part of Recommended.

MAIN uses 3,035 bytes at 0x4C000, an 8-byte descriptor at 0x49E20, four dispatch pointers and one display
builder hook at 0x021FFC. It reserves 52 bytes across unused RAM gaps
listed in [the manifest](patch.toml) and leases 64 bytes during acquisition.
The frozen graph uses private RAM, not FRAM. No saved scan or auto-resume.
