# Lifecycle bus: simulator checks only

No bench kit, installation, RF or hardware test is part of this experiment.

1. Run `mise -E h8 run verify-all lifecycle-bus scratch-bus`. The host model
   covers all 256 subscriber masks. The H8 driver checks actual dispatch,
   skipped invalid pointers, stock call count, register and CCR restoration,
   event order and a request from inside a callback.
2. Run `mise -E h8 run test-acceptance --zip "$ZIP" lifecycle-bus scratch-bus`
   with [private simulator inputs](../../CONTRIBUTING.md). Verify that an
   empty table gives stock UI and FRAM results and that slot 1 of the
   synthetic stack sees INIT and the expected range of slow pulses.
3. Before adopting real clients, test worst-case slot occupancy, actual
   service latency, nested stack use, standby/CAT wake, watchdog and soft
   reset paths, update/alignment exclusion and the per-client ordering
   gates in the [audit](../../docs/main-buses.md). Not proven on hardware.
