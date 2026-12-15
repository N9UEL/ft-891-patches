# SWR meter verification — simulator only

- Run `mise -E h8 run verify-all swr-meter`. The host test checks every
  corrected byte pair and every raw pair/scale combination. The direct-call
  CPU test covers threshold rounding, saturation, erased correction, overflow
  and high ratios. Neither uses measured detector data.
- With the [local fixtures](../../CONTRIBUTING.md#dual-mcu-acceptance-tests-running-locally-requires-your-own-stock-firmware),
  run `mise -E h8 run test-acceptance swr-meter atas-tune swr-replay`.
  Check the provider changes erased MAIN space only. ATAS and replay run
  separately without the provider.
- No standalone hardware procedure. See [Manual SWR Plot](../swr-plot/bench-card.md). These tests do not establish
  calibration, RF accuracy, settling, safe TX duration or cutoff.
