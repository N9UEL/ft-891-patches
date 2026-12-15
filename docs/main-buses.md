# MAIN bus adoption audit

The [lifecycle dispatcher](../patches/lifecycle-bus/README.md) and
[temporary workspace](../patches/scratch-bus/README.md) are separate,
opt-in simulator prototypes. [#107](https://github.com/rwjblue/ft-891-patches/issues/107)
and [#108](https://github.com/rwjblue/ft-891-patches/issues/108) track the
plans. No existing patch has changed dependencies. An exclusive screen
does not imply exclusive memory access.

## Registering a client

The [consumer ledger](../patches/README.md#main-bus-consumers) is generated
from local patch manifests. Only physical reservations belong in 891flash.
For example, a hypothetical borrower would add these fields to its own
manifest (illustrative, **not** a slot or ID assignment):

```toml
requires = ["lifecycle-bus", "scratch-bus"]

[lifecycle]
abi = 1
slot = 1

[workspace]
abi = 1
owner_id = 1
size = 44

[[target.main.ptr]]
address = 0x48204
symbol = "_example_event"
over = "erased"
```

A tick-only consumer omits the workspace table and scratch dependency.
Do not claim the provider's RAM again. Declare any private storage, including
a retained token, normally. Use the acquire and inspect calls, not a symbol
alias for the payload. Match the manifest owner and bound at all call sites.
Only providers declare `bus_abi`. The local allocation checker validates
ABI 1, unique slots and IDs, dependencies, pointer placement, capacity and
physical claims. Regenerate with `mise exec -- python -m tools.gen_catalog`
and run `mise run check`. Local declarations are not a runtime permission
system. Existing stack metadata still carries dependencies and physical
claims; outside tooling doesn't enforce the logical contract.

## Decisions for current patches

Baseline [fafc47e](https://github.com/rwjblue/ft-891-patches/tree/fafc47e56a41bb6cd0a7c9513c556aef8113ee7d/patches).
Compare [MAIN loop order](https://github.com/rwjblue/ft-891-firmware-study/blob/8af62dd2208a4d6f9a85734a7be5b0ed7373dd40/docs/main-architecture.md#L16-L46).
A post-scheduler tick does not reproduce a pre-stock timer wrapper,
a payload count or an every-pass check.

| Patch | Lifecycle | Workspace |
| --- | --- | --- |
| [softkey-pages](../patches/softkey-pages/plain.s) | First tick candidate. Preserve prompt, hint, assignment and release behavior. | Keep 34 bytes of cache/records and seven mixed-lifetime bytes. Even idle ticks write state. |
| [menu-favorites](../patches/menu-favorites/live.s) | Second tick candidate. Keep local checks at open, turn, draw and dismiss. | Six cache bytes plus four live bytes. A token costs as much as the editor. The direct-open ABI can't report busy. |
| [idle-multi](../patches/idle-multi/entry.s) | Keep input, preview and toast routing. No free-running timer to replace. | Keep cache and press state across the gesture. |
| [profiles](../patches/profiles/entry.s) | Function Pages owns picker cancellation and the 120-frame timeout. Keep synchronous actions and 45-frame feedback in Profiles. | Keep cursor, cache and one-byte staging. The 212-byte buffer is stack-local. |
| [key-bus](../patches/key-bus/entry.s) | Independent key phases. No extra modal slot. | Keep the press byte; it can coexist with an active lease. |
| [atas-tune](../patches/atas-tune/entry.s) | Keep the task 10 hook after stock checks and the 35-frame banner. | Keep 10 bytes. Init and delegated states reset six fine-state bytes even while idle. A lease would require guarded reads and resets, best = 99, busy handling and proven cleanup on all paths. |
| [quick-tune](../patches/quick-tune/entry.s) | Keep every-pass sequencer, power, meter and immediate cancellation paths. | Keep six bytes. Stop and unlocked are distinct. Never release on UI dismissal. |
| [band-filters](../patches/band-filters/patch.toml) | Exact in-place return. | Stock records. |
| [build-version](../patches/build-version/patch.toml) | On-demand formatting and CAT. | Fixed ROM and stock output buffers. |
| [data-wide-default](../patches/data-wide-default/patch.toml) | Constant edits. | No private state. |
| [dual-tx-meter](../patches/dual-tx-meter/patch.toml) | Keep paired per-frame render hooks. | Wire fields, not a persistent buffer. |
| [panel-relay](../patches/panel-relay/entry.s) | Exclude terminal update loop and preserve watchdog service. | Separate 516-byte update stack. |

## Migration gates

1. Compare soft-key hint 220→219, display window, assignment, second tap,
   Menu exit and idle writes. Compare favorites at 299/300 pulses, turn on
   expiry, focus refresh, dismissal, RX loss and stock focus expiry. Preserve
   the existing relative order. The current wrappers at 0x02A93C and
   0x02A940 chain to stock. Never register them directly as callbacks. Test
   standalone and combined, including same-pass input; keep the original
   hooks if the new position changes observable behavior.
2. For a borrower, prove that every access including init, inactive ticks,
   reset helpers and late callbacks is guarded. Exercise contention, poison,
   alternating owners, reboot during work and cleanup, fault, timeout and
   link loss. Check actual writes, not just the final screen. On failed
   cleanup retain ownership. Avoid persistent state in borrowed memory.
3. Preserve key-bus ordering and original compatibility exclusions, including
   modekeys vs softkey-pages and IF-SHIFT preserve vs band-filters. Leave
   the community scope reservation starting at 0xFF9100 alone. No stock
   receive buffers or FRAM are part of the workspace.
