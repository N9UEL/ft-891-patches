# MAIN TX Bus (simulator only)

TX Bus owns the two time-sensitive Quick Tune hooks. It adds no control,
changes no mode and initiates nothing by itself. [Quick Tune 2.1](../quick-tune/README.md)
and [SWR Sweep](../swr-sweep/README.md) share the timed CW request. ATAS and ordinary TX sources remain
stock. This isn't an RF cutoff or permission to change frequency.

## ABI 1

Check the word 0x5401 at 0x42500 before calling 0x42504 from the foreground.
R0H is the owner (1 = Quick Tune, 2 = SWR Sweep), R0L the operation. Sweep
also checks the extension word 0x5301 at 0x42502. Unknown operations and
owners return zero. Status and cancellation apply only to the calling
owner. Bit 2 of txb_active identifies Sweep even while draining. There is
no queue or retry.

| Operation | Result in R0L |
| --- | --- |
| 0 · status | 0 idle, 3 requesting with power lock, 2 draining with power lock |
| 1 · start | Quick Tune requires synchronous RUN_RX with MULTI alone; Sweep requires all keys released. 1 consumed (including stock error beep on band rejection), 0 refused. Check status for ownership. |
| 2 · cancel | Withdraw an active request, keeping the lock. Returns 2 on transition, otherwise 0. |

Status and cancel clobber R0 and CCR. Start uses the stock band-check and
VFO restore calling conventions. No interrupt or lifecycle callbacks.
Keep the current state until the next sequencer poll evaluates teardown.

## Ordering and storage

- 0x02E670 calls stock DATA PTT polling first. Only an active request can
  add the carrier bit. Check competing inputs, warnings, lockout and the
  timeout every pass (1,000 pulses for Quick Tune, 25 per Sweep point). A pulse isn't a
  watchdog. The next start is refused until stock sequencer, carrier gate
  and TX indication all clear.
- 0x02BC42 calls the stock tuner cap first, then limits an active or draining
  request to the lower of the result and 5 W. This is a setting, not a
  guarantee of actual output. Another TX source may keep the gate high.
- MAIN 01-10, 864 bytes starting
  at 0x42500 and six bytes at 0xFF9030 (guard, countdown, state and dial
  snapshot). No PANEL, FRAM or scratch lease. Never stack with old versions.

See [the stop experiments](../../docs/main-buses.md#swr-sweep-stop-experiment)
and [verification](bench-card.md).
