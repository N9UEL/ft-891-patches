# SWR Sweep · verification

**Version 0.3 has no hardware results.** Do not use it on-air. SWEEP
changes frequency and requests TX automatically on release of MULTI.
Repeat does not stop after three passes: the RX rests do not establish a
safe duty cycle or guarantee cooling. Never leave a sweep unattended or
adjust an antenna while active. Synthetic detector inputs are for
simulator tests only.

## Reproducible simulator checks

With the [local prerequisites](../../CONTRIBUTING.md), run:

- `mise -E h8 run verify-all tx-bus quick-tune swr-sweep swr-meter swr-replay`
- `mise -E h8 run test-acceptance swr-sweep tx-bus quick-tune test_swr_stop`

Check 41 points and exact VFO restoration on 20 m and 40 m. Include
ordinary dial steps, a front-panel CW → LSB change, both simplex VFOs and
the supported mode families. Check that a pending save records only the
starting frequency and a simulated mid-pass reset returns to it. Repeat
past three passes and past the former whole-session lease, verifying
new tokens only after RX rest at the original frequency. Check pause,
cursor, explicit restart, F exit, busy scratch, release timeout, competing
keys and PTT, lost PANEL ready, lease expiry, generation exhaustion,
reset, power targets, accessory state and FRAM write count. Check that
full-scale reflected input stops and discards the trace in single-pass
and repeat, even if it clears before the settled sample window. Verify
ordinary PTT and Quick Tune after the sweep. Never infer continuous RF
timing from sampled simulator flags.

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
  During any separately authorized repeat test, supervise every pass and
  verify actual cumulative TX duty and stock thermal behavior; neither is
  qualified by the simulator.
- Compare known loads against an independent analyzer at the same reference
  plane and frequencies. Disconnect the analyzer before applying TX power.
  Check for detector floor, settling, missing points and repeated minima.
  Never connect the transmitter output to a RigExpert analyzer.
- Document versions, setup and measurements separately from simulation.
  Do not infer authorization to radiate from an accepted stock band check.
