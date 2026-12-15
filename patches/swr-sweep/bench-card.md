# SWR Sweep · verification

**No hardware results yet.** Do not use this as an on-air analyzer. This
candidate automatically changes frequency and requests TX on release of
MULTI. Synthetic detector inputs are for simulator tests only.

## Reproducible simulator checks

With the [local prerequisites](../../CONTRIBUTING.md), run:

- `mise -E h8 run verify-all tx-bus quick-tune swr-sweep swr-meter swr-replay`
- `mise -E h8 run test-acceptance swr-sweep tx-bus quick-tune test_swr_stop`

Check 41 points and exact VFO restoration on 20 m and 40 m,
three forward passes, pause, restart, F exit and cursor. Check refusals,
busy scratch, release timeout, competing keys and PTT, lost PANEL ready,
lease expiry, reset, power targets, accessory state and FRAM write count.
Verify ordinary PTT and Quick Tune after the sweep. Never infer continuous
RF timing from sampled simulator flags.

## Separate physical qualification

- Require a correctly matched MAIN/PANEL build, backup and recovery plan,
  an isolated shielded RF setup, a suitably rated 50 Ω dummy load and
  time-resolved power measurement. No antenna, accessory, amplifier,
  external key or CAT controller. Confirm a clear, legal test setup first.
- Establish RX controls, displays and ordinary behavior before any TX test.
  First qualify one pass: verify actual frequency, peak power, dwell, RX
  between points, stop response, return to the exact initial frequency and
  absence of unexpected restart. Stop on any unexplained result. Do not
  test repeat until single-pass behavior and thermal limits are verified.
- Compare known loads against an independent analyzer at the same reference
  plane and frequencies. Disconnect the analyzer before applying TX power.
  Check for detector floor, settling, missing points and repeated minima.
  Never connect the transmitter output to a RigExpert analyzer.
- Document versions, setup and measurements separately from simulation.
  Do not infer authorization to radiate from an accepted stock band check.
