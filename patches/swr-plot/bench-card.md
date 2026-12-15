# Manual SWR Plot verification

**Simulator tested only.** No physical calibration, RF performance, timing
or installation result is claimed. This is not an automatic sweep.

- Run `mise -E h8 run verify-all swr-plot swr-meter swr-replay`. Check
  gate loss, grid edges, MHz rollover, marker positions and gap handling.
- With [private inputs](../../CONTRIBUTING.md), run
  `mise -E h8 run test-acceptance swr-plot swr-replay test_swr_session quick-tune`.
  Check empty vs partial records, invalid replacements, erased calibration,
  exact frequency, cursor, clearing and restart. Confirm no TX request or
  dial change from PLOT. Verify independent Quick Tune operation and that
  replay still says SIM. Synthetic calibration is a test input only.
- Before any hardware claim, independently verify normal UI, warnings,
  actual TX vs indicated frequency, detector floor, settling, repeated
  measurements and known loads against calibrated external instruments.
  A missing, implausible or stale result isn't a match. Don't infer an
  antenna or safe power range from the plot.
