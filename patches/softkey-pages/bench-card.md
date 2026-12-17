# Bench verification card — `softkey-pages`

Use this checklist when testing `patches/softkey-pages` (stacked with `patches/key-bus`, and optionally `menu-favorites` and `shift-multi`; do **not** stack with upstream `ft891_modekeys`) on a physical FT-891 running stock MAIN `01-10`.

## Partial radio check · 2026-12-12

[MAIN-only build `0CC-000QW3`, stock PANEL and DSP](../../docs/bench-2026-12-12.md) · v0.1, patch SHA-256 `7e9b167fc18bc4ff858590c82f69c3685487a8de03173767ca1a723af88d3f10` only.

- [x] Switch pages with F + CLAR and observe the A/B/C labels change. The double beep was initially confusing ([#69](https://github.com/rwjblue/ft-891-patches/issues/69)).

That trial didn't cover exact defaults, release behavior, rebinding or persistence.

## Paired radio check · 2026-12-12

[Paired `0CC-000QC7`](../../docs/bench-2026-12-12.md#paired-main-and-panel) · exact files unknown. The operator assigned a numbered item to one plain P1 key and used both a plain and a Shift shortcut on P2. Switching and the indicator worked. P2 was still displayed after a power cycle; persistence of all six bindings remains open.

## Pre-flight

- [ ] Built stackable `.patch.json` files against your verified local `AH065_M_V0110.bin`:
  - `mise -E h8 run build-patch patches/key-bus/patch.toml --image "$MAIN" --stackable --out /tmp/ft891_key_bus.patch.json`
  - `mise -E h8 run build-patch patches/softkey-pages/patch.toml --image "$MAIN" --stackable --out /tmp/ft891_softkey_pages.patch.json`
- [ ] Confirmed `891flash` (`ft891patch`) accepts stacking `key-bus` + `softkey-pages` (+ `menu-favorites` / `shift-multi`) and manually excluded `ft891_modekeys.patch.json`. `891flash` does not enforce the `conflicts` metadata; the two patches can overwrite each other’s assignments.
- [ ] Noted current `[A]`/`[B]`/`[C]` soft keys before flashing; flashed via `891flash` and confirmed clean power-on boot.

## 2.0 · Hybrid per-mode P1 + universal P2 ([#133](https://github.com/rwjblue/ft-891-patches/issues/133)) — future receive-only qualification, not performed

- [ ] Verify non-destructive upgrade from existing `softkey-pages 1.x` or `modekeys 1.0` FRAM: first boot preserves prior keys without immediately erasing legacy FRAM.
- [ ] On Page 1 (`P1`), switch between SSB, CW, DATA-U, and FM (via Mode popup, `mode-select`, band hop, `[A/B]`, or CAT `MD`): verify each mode class loads its own independent `[A]`/`[B]`/`[C]` bank immediately and survives a power cycle.
- [ ] Toggle to universal Page 2 (`[F]` + `[CLAR]`, badge `P2`): cycle SSB → CW → DATA → FM and verify Page 2 stays active; toggle back to `P1` and verify the *new* mode's Page 1 bank loads.
- [ ] Browse Menu on SSB, CW, and P2: check bank hints (`SSB: A B C`, `CW:  A B C`, `P2:  A B C`), double-tap prompt (`SSB A?A=OK`), and confirmation (`SSB A DONE`). Verify Menu shortcuts on one mode bank do not leak into other modes.
- [ ] With Menu Favorites 1.9 and Function Pages 0.6, check CAT `FK01C` returns `FAV,007`, `MODEKEYS,FFF`, `PAGES,038` (+ `MULTI,002` if Shift MULTI installed), `END`; `PAGES,P1A` returns `FK01E,SLOT;`. Check cross-mode `MENU:`/`FUNC:`/`PAGE:MODS` writes without switching mode or page.

## 1.3 · MODS over CAT — future receive-only qualification, not performed

- [ ] Use the precautions below with Menu Favorites 1.7, Function Pages 0.5
  and installed tools. **Never press a tool shortcut or push MULTI on a tool.**
  Record all six keys and the active page before making changes.
- [ ] Follow the [picker example](README.md#assign-mods-and-tools-over-cat)
  on each page. Expect just the installed choices; check `N` for PROFL/PLOT.
  Confirm `Q` agrees. Without tools, expect `END` at `000`.
- [ ] After confirmation assign **the grid** to an inactive letter and read
  it back. No page flip, grid opening or TX indication. Verify after switching
  and restarting. Replace it from the panel and reread over CAT. Recheck the
  other letters, Shift favorites and Shift MULTI, then restore the original assignments and page.

## 1.2 · FK v1 — future receive-only qualification, not performed

- [ ] Record build digests, CAT rate, active page, all six assignments, Shift
  favorites and power values. Use exclusive CAT, idle RX, TX Watch off and
  `AI0`. No PTT, carrier or tool presses. Stop on unexpected traffic, errors
  or timeout; don't automatically retry a write.
- [ ] With Menu Favorites 1.4, check the [P2C exchange](README.md#configure-per-mode-p1-and-universal-p2-over-cat).
  Require `PAGES,03F`, no `KEYS`. Verify P1 stays visible, no menu opens,
  power stays put and only P2C changes. Recheck after a flip and cold restart.
- [ ] On the active page, replace a numbered shortcut with the underlying
  receive-only function. Verify the label and exact read-back, then rebind
  in F-LIST and verify again before switching. Repeat on the other page.
  Check Shift independently. Read existing MODS IDs without invoking them.
- [ ] Restore all original assignments and the original page. Recheck after
  restart. Record serial timing and any uncertain saves separately.

## RX-only retest · 0.3 ([#71](https://github.com/rwjblue/ft-891-patches/issues/71))

- [ ] Record exact artifact digests, original page, both sets of assignments, Shift slots and both HF watt settings. Stay on receive, no PTT or carrier tests.
- [ ] Browse to 16-03 on P1. Check the brief `P1 TAP ABC` hint. Tap A; verify `P1 A? A=OK`. Wait three seconds or scroll away: no change. Tap A, check the prompt, tap A again; expect `P1 A SAVED`. No value change.
- [ ] Exit. Check plain HFP, Shift KEY and P2 WDH independently before and after restart. With `menu-favorites` 0.5, check Shift KEY shows the current keyer type. Dismiss, tap P1 A, check HF PWR and watts, turn one click, then restore. Without it, expect 16-03 highlighted, not editing.
- [ ] Check another letter and page, an ordinary numbered row and a long hold for Shift. Replace a numbered key via F-LIST, restart, and check the other five keys, focus, indicators and plain CLAR. Restore original settings, keys and page.

## RX-only page indicator retest · introduced in 0.2

- [ ] Record the MAIN digest, current page, both sets of assignments and any active indicators. On normal RX expect `P1` or `P2` in the lowest free left slot. With all five occupied, expect no page badge. Check legibility at normal viewing distance.
- [ ] Hold F briefly. Expect the same current badge plus inverted `PG2` from P1 or `PG1` from P2 over CLAR. Release without tapping: no page change. Repeat and tap CLAR: verify the new badge after release without relying on the beep.
- [ ] Give both pages the same labels, switch to P2, then power-cycle. Confirm P2 and the assignments, switch back to P1 and restore both sets of keys and the original page.
- [ ] Compare plain CLAR, MON status, WIDTH bar, scope, F-LIST and Menu before and after. Check for a missing indicator, duplicate badge or covered text.

## Functional checks (fresh defaults)

- [ ] **First flip (`[F]` + `[CLAR]`):** From normal operating screen, hold `[F]` and tap `[CLAR]`.
  - Expected: Confirmation beep; `[A]`/`[B]`/`[C]` labels immediately switch to Page 2 defaults (`WDH`, `DNR`, `MON`); releasing `[F]` does **not** open `F-LIST`.
- [ ] **Flip back (`[F]` + `[CLAR]`):** Hold `[F]` and tap `[CLAR]` again.
  - Expected: `[A]`/`[B]`/`[C]` immediately return to your original Page 1 soft keys.
- [ ] **Stock `F-LIST` rebinding per page:** Flip to Page 2, open `F-LIST`, long-hold `[B]` to assign `SPD` (or `NB`). Flip back to Page 1, then back to Page 2.
  - Expected: Page 1 is unchanged; Page 2 remembers `SPD` on `[B]`.
- [ ] **Power-cycle persistence:** Leave the radio on Page 2, power off for 5 s, power back on.
  - Expected: Boots directly onto Page 2 with your customized keys; `[F]` + `[CLAR]` still flips cleanly back to Page 1.

## Non-regression checks

- [ ] **Plain `[CLAR]`:** Short-tapping `[CLAR]` on the operating screen still toggles RIT/XIT normally; `[CLAR]` in Menu Edit mode still resets the item to default.
- [ ] **Popup/menu guards:** While in Menu mode, `F-LIST`, Band popup, Mode popup, or Memory list, `[F]` + `[CLAR]` does **not** flip pages.
- [ ] **Full stack:** Stack `key-bus` + `menu-favorites` + `shift-multi` + `softkey-pages` together and confirm `[F]`+`[A]`/`[B]`/`[C]`, `[F]`+`MULTI`, and `[F]`+`[CLAR]` all coexist cleanly.
