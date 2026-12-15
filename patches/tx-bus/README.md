# MAIN TX Bus (simulator only)

TX Bus owns the two time-sensitive Quick Tune hooks. It adds no control,
changes no mode and initiates nothing by itself. Only [Quick Tune 2.1](../quick-tune/README.md)
can request the existing timed CW tune. ATAS and ordinary TX sources remain
stock. This isn't an RF cutoff or permission to change frequency.

## ABI 1

Check the word 0x5401 at 0x42500 before calling 0x42504 from the foreground.
R0H is the owner (1 = Quick Tune), R0L the operation. Unknown owners and
operations return zero without touching state. There is no queue or retry.

| Operation | Result in R0L |
| --- | --- |
| 0 · status | 0 idle, 3 requesting with power lock, 2 draining with power lock |
| 1 · start | Only for synchronous RUN_RX with MULTI alone. 1 consumed (including stock error beep on band rejection), 0 refused. Check status for ownership. |
| 2 · cancel | Withdraw an active request, keeping the lock. Returns 2 on transition, otherwise 0. |

Status and cancel clobber R0 and CCR. Start uses the stock band-check and
VFO restore calling conventions. No interrupt or lifecycle callbacks.
Keep the current state until the next sequencer poll evaluates teardown.

## Ordering and storage

- 0x02E670 calls stock DATA PTT polling first. Only an active request can
  add the carrier bit. Check competing inputs, warnings, lockout and the
  1,000-pulse timeout every pass as in Quick Tune 2.0. A pulse isn't a
  watchdog. The next start is refused until stock sequencer, carrier gate
  and TX indication all clear.
- 0x02BC42 calls the stock tuner cap first, then limits an active or draining
  request to the lower of the result and 5 W. This is a setting, not a
  guarantee of actual output. Another TX source may keep the gate high.
- Reuses Quick Tune's original reservation: MAIN 01-10, 764 bytes starting
  at 0x42500 and six bytes at 0xFF9030 (guard, countdown, state and dial
  snapshot). No PANEL, FRAM or scratch lease. Never stack with old versions.

See [the stop experiments](../../docs/main-buses.md#swr-sweep-stop-experiment)
and [verification](bench-card.md). The distributed provider has no SWEEP start command. Only the
[RadioSim experiment](../../docs/main-buses.md#automatic-swr-scan-in-radiosim)
assembles a second owner.
