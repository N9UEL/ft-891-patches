# Function pages · MAIN 01-10 · simulator only

[Issue #106 and LCD captures](https://github.com/rwjblue/ft-891-patches/issues/106)
· [Test checklist](bench-card.md)

Tap F through the stock pages. With subscribers, MODS appears between the
last enabled page and FUNCTION-1. Turn MULTI to highlight a tool and push
it once to select. Tap F to continue or hold F to close. Nothing is saved;
the cursor survives a visit, not a restart. No soft-key assignments.

**The patch alone adds no visible page.** Only [test fixtures](probe.s)
register entries so far. SWEEP and QTUNE count selections in the simulator;
they do not start a sweep, tuning, or TX. No live handoff, second category,
builder inclusion or hardware qualification yet.

## How it fits

- MAIN 0x004EE4 sees the next valid stock page. On wrap, keep the current
  stock page under MODS and defer the normal page save until the next F tap.
  Never append an index to the six-element stock cursor array.
- At 0x022308 call the stock grid builder once and rewrite only its grid
  block before display comparison. Keep stock PANEL and the common payload.
  Layouts 5, 10, 3 and 2 support up to 2, 3, 5 and 6 tools respectively.
  Some layouts leave empty boxes. Empty boxes aren't selectable.
- [Key Bus 1.1](../key-bus/README.md) modal slot 4 and turn slot 0 keep
  stock actions and assignments out of the grid. Require its KBT1 marker at
  init. A press owns the gesture through release, even after dismissal.
- [Lifecycle](../lifecycle-bus/README.md) slot 2 counts tools on INIT and
  drops ownership on cancellation or loss of the RX grid. No timer hook,
  FRAM, or scratch lease. A future tool must manage its own lifetime.

## Experimental tool interface

Six optional erased MAIN pointer slots starting at 0x49000, four bytes
apart. Use a placed even callback in [0x40000, 0x60000) and declare a
function-pages dependency. Holes are skipped in display and selection order.
Use ER0–3 and flags for scratch; preserve ER4–6 and SP. Return normally.

- R0L = 0: draw exactly one attribute byte (length 1–5) and five padded
  characters at ER1. No side effects. Called on frame construction.
- R0L = 1: initial MULTI press only. **Inert clients only.** No permission
  to transmit, write settings, or synthesize a chord. Real integrations
  need explicit entry checks and a fresh gesture after the page closes.

The local allocations in [patch.toml](patch.toml) are provisional. Check
upstream ledgers again before distributing this or the expanded key bus.
