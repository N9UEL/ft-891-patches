# SWR Sweep · experimental bench candidate

**SWEEP transmits automatically on 41 frequencies.** This is not a
receive-only analyzer. Tested only in
RadioSim. Use a rated shielded load, not an antenna, for bench evaluation.
Keep clear of the RF path. Never adjust or touch an antenna during a sweep.
Read the [bench card](bench-card.md) first.

## Controls

- Open MODS with F, highlight SWEEP with MULTI. Click once for one
  left-to-right pass (RUN). Hold for about a second and release for three
  passes (RPT), with an RX pause between them. A two-second hold cancels.
  The first bench version deliberately bounds repeat; it isn't a continuous
  unattended transmitter.
- Click MULTI during a pass to stop, restore RX and freeze the readings.
  Turn MULTI on the frozen graph (AUT) to inspect. Click to start a new pass
  or hold for repeat. Tap F to exit. The graph has no review timeout.
- A competing input or warning aborts instead of pausing. Releasing PTT
  does not restart a sweep. A separate stock TX source can keep the radio
  transmitting at a temporary frequency. The patch waits for RX before
  restoring and will not undo a separate VFO frequency change.

## Reading the graph

The 200 kHz span is centered on the starting frequency rounded to the nearest
kHz. The cursor advances in 5 kHz steps. On repeat, the old trace remains
ahead of the marker. Only compare completed passes. LOW is the lowest
valid indication, not a calibrated resonance measurement. Gaps include
weak forward, zero reflected, saturated and unstable readings. TNR ? means
the antenna path is unknown. No tuner or antenna commands.

Only VFO A simplex LSB or USB with a rounded center of 7.101–7.199 or
14.101–14.249 MHz is supported. These are test windows, not operating
permissions. Factory checks still apply to each point. The 5 W limit is a
setting, not a measured peak. See [measurement and stopping limits](../../docs/main-buses.md#automatic-swr-sweep-in-radiosim).

## Build

Pair MAIN 01-10 with PANEL 01-01. Include Key Bus, Lifecycle Bus, Scratch
Bus, Function Pages, TX Bus 0.2, SWR Meter and the SWR Plot Display 0.3
provider. Quick Tune is optional. Never combine with a synthetic subscriber
or overlay older provider versions. Not part of Recommended.

MAIN uses 2,617 bytes at 0x4C000, four dispatch pointers and one display
builder hook at 0x021FFC. It reserves 52 bytes across unused RAM gaps
listed in [the manifest](patch.toml) and leases 64 bytes during acquisition.
The frozen graph uses private RAM, not FRAM. No saved scan or auto-resume.
