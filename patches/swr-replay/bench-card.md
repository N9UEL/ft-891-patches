# SWR replay · simulator only

Do not flash this prototype. No hardware test or transmit step is defined.

From the checkout root, run `mise -E h8 run verify-all swr-replay`.

- [Host test](test_host.c): record layout, rejected samples, invalid ranges,
  cursor bounds and discard at every sample count. Late samples and cursor
  changes are rejected until a fresh start. This is a host fixture, not firmware.
- [H8SX test](test_sim.s): call the renderer on synthetic records and check
  LCD bytes, markers, missing values, tie order, scales, unfinished and
  empty frames, edge cursors, register/stack balance and buffer guards.
- With the [local simulator prerequisites](../../CONTRIBUTING.md), run
  `mise -E h8 run test-acceptance --zip "$ZIP" swr-replay`. The
  [dual-MCU tests](test_acceptance.py) compare MAIN and PANEL images,
  boot, F-LIST navigation and restart against stock. At each checkpoint
  they check the LCD, FRAM contents and write count, TX LED and DSP TX state.
  This verifies isolation, not invocation: stock has no hook to the renderer.
- Add the filter `test_swr_session` to run the interactive in-memory fixture.
  Check the progressing and completed PANEL record, LCD marker bytes,
  cursor motion, cancellation, dismissal, scope entry and lease cleanup.

Not covered: a radio-side session, warning overlays, live acquisition,
measurements, or physical LCD timing.
