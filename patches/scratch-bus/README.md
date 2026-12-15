# MAIN shared scratch workspace · ABI 1

[Plan](https://github.com/rwjblue/ft-891-patches/issues/108) ·
[Local consumer registry](../README.md#main-bus-consumers) ·
[Simulator checks](bench-card.md)

A single 96-byte temporary workspace, permanently reserved **once** when
installed. It is not heap memory and does not reclaim any existing patch's
RAM. The provider depends on [lifecycle-bus](../lifecycle-bus/README.md)
slot 0. No key handler or stock hook. No current feature acquires a lease.

## Four fixed MAIN calls

Use full-width unsigned arguments unless a byte register is named. ER0–3
and CCR are scratch. Preserve the returned token privately, not in the
workspace, and pass it in ER0 on every subsequent call.

| Entry | Input | Result |
| --- | --- | --- |
| 0x48400 acquire | ER0 owner 1–254, ER1 size 1–96, ER2 TTL 1–65535 nominal slow ticks | ER0 token or zero. Busy includes same-owner reentry. |
| 0x48404 inspect | ER0 token | ER0 phase (2 active, 3 cleanup), ER1 payload pointer, ER2 reason. Invalid or released: all three zero. |
| 0x48408 finish | ER0 token, R1L reason (0 normal) | ER0 = 1 only for the first transition from active to cleanup. |
| 0x4840C confirm | ER0 token | ER0 = 1 only for a matching lease in cleanup. |

Stock RAM clear starts the provider unavailable. INIT establishes free (1).
Acquisition increments a 24-bit generation, packs the owner into the low
byte and clears **all** 96 bytes before returning. Generation exhaustion
refuses further grants until reset. Tokens never cross a RAM-clear epoch;
reset all clients and discard queued operations. Zeroing is not sufficient
initialization for clients with nonzero sentinels.

Only use the pointer in the current foreground callback, after checking the
full token and phase. Don't cache it, use ISR access, re-enter the provider
or hold it across another client's code. This is cooperative, **not** memory
protection. The manifest size is a reviewed maximum, not a bounds check on
individual stores. Don't write beyond it. The provider cannot detect an
uncooperative client or confirm that an accessory is idle.

Finish, lifecycle CANCEL and expiry all enter cleanup, keeping the token and
first reason. Timeout (255) is local: inspect on every TICK, even without a
CANCEL. Slot zero runs before clients. In cleanup, do teardown only. Keep
the lease until pending users are drained and cleanup has actually finished;
**then** confirm. If cleanup cannot be confirmed the block stays unavailable.
No automatic steal or resume. No timer here is a physical interlock.

## Physical reservation

MAIN 01-10 code [0x48400, 0x48542), 322 bytes. Its pointer uses four of
the lifecycle provider's slot bytes. [0xFF9094, 0xFF90FC) is 104 bytes:
32-bit token, 16-bit countdown, phase byte, reason byte, payload starting
at 0xFF909C. No FRAM. No dependency on stock spectrum buffers. With both
providers the local experimental MAIN scratch region has 68 unclaimed
bytes in separate holes, not one contiguous block. See [how to register a
consumer](../../docs/main-buses.md).
