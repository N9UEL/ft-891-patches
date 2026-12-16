# Shift MULTI (`shift-multi`)

Hold **F** and turn **MULTI** on the receive screen to adjust one setting
without giving up a soft key. For example, keep DNR on MULTI and use F + turn
for CW speed. Release F and the next plain turn goes back to the radio.
There is no need to deselect DNR. Plain turns, pushes and long holds don't
assign or invoke this shortcut.

**0.4.0 · Simulator tested.** MAIN 01-10, requires [Key Bus](../key-bus/README.md).
The earlier on-radio SPEED check in [#70](https://github.com/rwjblue/ft-891-patches/issues/70)
doesn't qualify this version. See the [bench card](bench-card.md).

## Use and assign

- **Preview before turning.** Dismiss any open value box, then
  hold F for about a quarter second and check
  `MLT:`. The first turn replaces the preview with the adjustment. Turning
  earlier can already change the value. The default is **16-01 HF SSB PWR**,
  which changes the saved power setting, not a measurement. Check it before TX.
- **F-LIST:** Highlight an adjustable function such as SPD, WDH or MON.
  Hold F and promptly push MULTI, before the one-second hold action. A
  confirmation beep and the grid closing indicate assignment. Enable the
  function separately in a supported mode; a binding doesn't enable it.
- **Numbered Menu:** Hold F for two seconds to open Menu. Highlight an
  editable row (01-01 through 16-23) without entering edit mode. Hold F and
  promptly push MULTI. After the beep, tap F to leave Menu. Reset and
  firmware version rows cannot be bound.
- **Adjust:** On the normal RX screen, hold F and turn MULTI. Keep holding
  F for more steps, even if the value box times out. Release F to finish
  without opening F-LIST. An unshifted turn always goes to the original
  handler, even when it would do nothing. During TX both turns defer to stock.

Upgrading keeps the previous **shifted** assignment. The former plain-turn
assignment has no effect, and holding MULTI alone no longer binds anything.

## Configure over CAT

With [Menu Favorites 1.8](../menu-favorites/README.md#changing-a-favorite-over-cat),
FK v1 exposes only `MULTI,SHIFT`. The mask is `002`: SHIFT keeps bit 1;
NORMAL is unavailable (`SLOT`), not renumbered or redirected. Without a
matching owner there is no MULTI row and requests return `RESOURCE`.

On idle RX, use one exclusive connection with TX Watch off and `AI;` →
`AI0;`. Example: assign MONITOR without changing its level. Follow each
returned cursor to END; the plain layout may be absent, PAGES or MODEKEYS
instead of KEYS.

| Request | Reply on a global-key build |
| --- | --- |
| `FK01C,00;` | `FK01C,00,FAV,007,01;` |
| `FK01C,01;` | `FK01C,01,KEYS,007,02;` |
| `FK01C,02;` | `FK01C,02,MULTI,002,03;` |
| `FK01C,03;` | `FK01C,03,END;` |
| `FK01R,MULTI,SHIFT;` | `FK01V,MULTI,SHIFT,MENU:1601;` |
| `FK01Q,MULTI,SHIFT,FUNC:03;` | `FK01Q,MULTI,SHIFT,FUNC:03,Y;` |
| **After confirmation:** `FK01W,MULTI,SHIFT,FUNC:03;` | `FK01V,MULTI,SHIFT,FUNC:03;` |
| `FK01R,MULTI,SHIFT;` | `FK01V,MULTI,SHIFT,FUNC:03;` |

Probe first. Only the panel's adjustable functions and editable Menu rows
qualify. Stop on errors or uncertain replies. After `SAVE`, reconnect,
rediscover and reread the binding; don't assume rollback.

## Implementation

Key Bus slots: F press, short release and long hold (key 1), F chord
(MULTI, key 0) and preview slot 2. Stock F down closes Menu immediately.
On editable browse rows only, defer that exit to F release or the hold
threshold so the chord can arrive. No bare MULTI button slots are installed.
The rotation hook at `0x00B98C` clears only our own temporary display focus
before stock handoff. The overlay hook at `0x022F6C` renders a Menu title
and value or delegates a function adjustment to the stock renderer.

### Optional FK owner

[Menu Favorites](../menu-favorites/fk-multi.s) checks `FKM2` at `0x469FC`
and verifies the two preceding pointers against the installed F chord and
rotation call. The [owner](fk-multi.s) supplies eligibility at `0x46A00` and
read/write at `0x46A04`. Mixing old and new owners disables dial CAT access.

The FRAM record remains `0x5804`–`0x5806`: marker M, reserved byte, binding.
Never interpret the reserved byte as a setting. Preserve it on valid-record
updates, even if it would have been an invalid assignment. A bad marker or
shifted value uses the default. Cold CAT reads confirm an invalid record twice;
reads, rejections and unchanged writes don't seed FRAM. A panel preview can seed
it. Writes check the loaded record against FRAM, recheck idle RX and verify all
three saved and live bytes. Failed verification invalidates the cache.

Run `mise -E h8 run verify-all shift-multi` and the
[dual-MCU tests](../../CONTRIBUTING.md#dual-mcu-acceptance-tests-running-locally-requires-your-own-stock-firmware).
