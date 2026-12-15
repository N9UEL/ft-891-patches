# Function pages · MAIN 01-10 · simulator only

[Issue #106 and LCD captures](https://github.com/rwjblue/ft-891-patches/issues/106)
· [Test checklist](bench-card.md)

Tap F through the stock pages. With subscribers, MODS appears between the
last enabled page and FUNCTION-1. Turn MULTI to highlight a tool and push
it once to select. Tap F to continue or hold F to close. The MODS cursor
survives a visit, not a restart. No soft-key assignments.

**The patch alone adds no visible page.** [Profiles](../profiles/README.md)
registers PROFL, which opens its own four-slot selection screen. Tap F there
to return to MODS without losing your place, or hold F to exit. [Quick Tune](../quick-tune/README.md)
registers QTUNE. **Pressing MULTI on QTUNE immediately requests a tuning
carrier.** There is no confirmation screen. [Synthetic SWEEP](../swr-replay/README.md) remains a test fixture.
The grid itself needs no PANEL changes. No hardware qualification.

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
  FRAM, or scratch lease. Picker grids expire after 120 display frames. A preview
  supplies its own bounded lifetime.

## Experimental tool interface

Six optional erased MAIN pointer slots starting at 0x49000, four bytes
apart. Use a placed even callback in [0x40000, 0x60000) and declare a
function-pages dependency. Holes are skipped in display and selection order.
Use ER0–3 and flags for scratch; preserve ER4–6 and SP. Return normally.

- R0L = 0: draw exactly one attribute byte (length 1–5) and five padded
  characters at ER1. No side effects. Called on frame construction.
- R0L = 1: SELECT on initial MULTI press. Return R0 = 0x5047 (PG) to open a
  child grid, 0x5056 (PV) to open a preview or, since 0.4, 0x5258 (RX) to
  close F-LIST and run an action on the same press. Otherwise stay on MODS.
  The opening gesture cannot activate a child.
- R0L = 2: render all 109 bytes at ER1, including the cursor, layout, title
  and unused cells. Stock PANEL inverts the selected cell in layout 9.
- R0L = 3: turn one step in the child (R0H bit 2 set for reverse).
- R0L = 4 or 5: fresh MULTI tap or hold. Function Pages closes the grid
  before dispatch. The tool must recheck its own operating conditions before
  acting. A chord or loss of focus cancels the pending press.
- R0L = 7: RUN_RX. After SELECT returns RX, Function Pages closes the grid
  and calls the same tool synchronously, before release. The tool must check
  its own RX and safety conditions. Older providers never send RUN_RX.
  Quick Tune occupies slot 1 (0x49004); Profiles uses slot 3 (0x4900c).

The cursor on MODS stays fixed while its selected tool owns a child.
Picker (PG) state is disposable. No dismissal event runs for pickers.
There is no implicit workspace lease or permission to request TX.

### Read-only previews (Function Pages 0.3)

Return R0 = 0x5056 (PV) on SELECT to open a preview. It receives DRAW_PAGE
and TURN like a picker but never TAP or HOLD. A fresh MULTI press or short F
returns to MODS; long F closes F-LIST. Return R0 = 0 on DRAW_PAGE after
filling the grid, or 0x424B (BK) to fall back to MODS in that same frame.

On exit, including loss of focus or lifecycle cancellation, the provider
clears preview ownership and calls the selected tool once with R0L = 6
(DISMISS). Release active resources synchronously. If slot zero has already
revoked a lease, finish teardown during lifecycle CLEANUP instead. Reset
uses INIT, not DISMISS. See the [SWEEP fixture](../../tests/acceptance/swr-session/session.s).

The local allocations in [patch.toml](patch.toml) are provisional. Check
upstream ledgers again before distributing this or the expanded key bus.
