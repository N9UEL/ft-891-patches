# Bench verification card — `idle-multi`

Use this checklist when testing `patches/idle-multi` (stacked with `patches/key-bus`, and optionally `patches/menu-favorites`) on a physical FT-891 running stock MAIN `01-10`.

## 0.3 · FK v1 — future receive-only qualification, not performed

- [ ] Use Menu Favorites 1.6, Key Bus and Display Bus. Record build, layout,
  CAT rate, Menu cursor, power and monitor level. Use exclusive idle RX with
  TX Watch off, no keys held and `AI;` → `AI0;`. Stop on any error, unsolicited
  data, timeout or mismatch. Never retry an uncertain write.
- [ ] Walk discovery through `END`, recording `MULTI,003` separately from the
  plain layout. Record both assignments. Follow the [Shift example](README.md#configure-both-dials-over-cat)
  if not already bound to MON. Check no spontaneous preview, toast, focus,
  setting or key change. Hold F **without turning** and check `MLT:MON`.
- [ ] Change NORMAL to a different receive-only binding, checking `Q` and
  confirming before `W`. Reread both, restart and check again. Rebind one
  dial from the panel and read it immediately after exit. Restore and verify
  both after a cold restart. Record timing and any errors. Keep turn behavior
  and [#70](https://github.com/rwjblue/ft-891-patches/issues/70) separate.

## Suspected problem · 2026-12-12

[MAIN-only build `0CC-000QW3`, stock PANEL and DSP](../../docs/bench-2026-12-12.md) · v0.1, patch SHA-256 `5e7769b3221f543052f593abd91840af188fb36dd477c065def1c2004c151632` only.

**Inconclusive ([#70](https://github.com/rwjblue/ft-891-patches/issues/70)), not a pass.** F + turn beeped and dismissed the Shift preview. Plain MULTI showed no effect after an attempted WDH binding.

- [ ] Record binding confirmation, mode, knob focus and WIDTH enable. Compare actual values before and after each turn independently of the display; check the power setting before any TX.

## Short RX-only retest · 0.2 (pending)

- [ ] Record MAIN digest, mode, page, A/B/C labels, focus and original settings. Stay in receive. Check Menu 16-01 directly before and after, even in CW. Stop if the preview isn't the intended binding.
- [ ] In CW, activate SPEED in the function grid with a short MULTI push. Tap F to dismiss the value, then F + push MULTI on SPEED to bind Dial 2. Confirm `MLT:SPD` before turning. With F held about half a second, turn one click then another. Expect one WPM step each and a visible SPEED value. Release F: no list or Menu. Check speed again after restart.
- [ ] Enable WIDTH in CW, away from the limit. Long-hold MULTI on WDH in the grid to bind Dial 1. With Quick Dial, VFO-B and Clarifier off and a non-adjustable key such as TNR focused, compare the width and bar after each click. Repeat with WIDTH off (no adjustment) and with page 2 DNR focused (stock DNR owns the knob).
- [ ] For a Menu binding, check the first turn replaces the preview with **two lines**, then check the next turn, release and saved value. Restore settings and bindings. Do not infer power from a beep or missing feedback.

## Pre-flight

- [ ] Built stackable `.patch.json` files against your verified local `AH065_M_V0110.bin`:
  - `mise -E h8 run build-patch patches/key-bus/patch.toml --image "$MAIN" --stackable --out /tmp/ft891_key_bus.patch.json`
  - `mise -E h8 run build-patch patches/idle-multi/patch.toml --image "$MAIN" --stackable --out /tmp/ft891_idle_multi.patch.json`
- [ ] Confirmed `891flash` (`ft891patch`) accepts stacking `key-bus` + `idle-multi` (+ `menu-favorites` if desired) with clean `base_sha256`, matching hook `expect` bytes at `0x00b98c` and `0x022f6c`, and `0xFF` erased cave and pointer slots.
- [ ] Flashed via `891flash` and confirmed clean power-on boot.

## First-boot defaults (Dial 1 = `WDH`, Dial 2 = `16-01 HF SSB PWR`)

- [ ] **Dial 1 when idle:** Focus a non-adjustable soft key (e.g., `SPL`, `NAR`, or `VOX`) so Quick Dial is off, then turn **MULTI**.
  - Expected: With WIDTH enabled, adjusts **`WDH`** (IF Width) on the stock DSP bar. With WIDTH off or in FM, confirm the next Quick Dial or VFO-B turn still works; `[A]`/`[B]`/`[C]` soft keys remain unchanged.
- [ ] **Dial 2 (`[F]` + turn `MULTI`):** Hold **`[F]`** and turn **MULTI** (both with Quick Dial ON and OFF), then release **`[F]`**.
  - Expected: Adjusts **`16-01 HF SSB PWR`** live, shows `HF SSB PWR` above the new watt setting in the operating-screen toast bar, persists across power cycle, and releasing `[F]` does **not** open `F-LIST` or Menu.
- [ ] **Immediate transition back to stock:** Right after `[F]` + turn `MULTI` with Quick Dial ON, release `[F]` and turn plain **MULTI**.
  - Expected: Immediately steps VFO/Quick Dial without getting stuck on the Menu toast.

## On-radio rebinding & persistence

- [ ] **Short-tap safety in Menu browse:** Open Menu (`[F]` hold), scroll to `16-01`, briefly tap **MULTI**.
  - Expected: Enters Menu Edit mode normally (does NOT rebind Dial 1).
- [ ] **Long-hold Menu bind (Dial 1):** In Menu browse, scroll to `16-03 HF PWR` (or `11-07 SSB BFO`) and **long-hold MULTI (~1 s)** until confirm beep.
  - Expected: Idle plain `MULTI` now adjusts that Menu item with a live toast.
- [ ] **`[F]` + push `MULTI` bind (Dial 2):** In `F-LIST`, highlight an enabled `SPD` (CW WPM) or `MON`, press **`[F]` + push `MULTI`**.
  - Expected: Confirm beep, `F-LIST` closes, `[F]` + turn `MULTI` now adjusts `SPD`/`MON`.
- [ ] **Power-cycle persistence:** Power off 5 s, power on, verify both custom dials persist from FRAM `0x5804`–`0x5806`.

## Non-regression checks

- [ ] **Quick Dial / VFO-B / Clarifier / adjustable soft keys (`WDH`, `MON`, `SFT`, `NB`, `DNR`):** Plain `MULTI` behaves 100% identically to stock.
- [ ] **Menu `17-01 RESET`:** Pressing/holding `MULTI` on `17-01` behaves identically to stock (cannot be bound to a dial).
- [ ] **Stacking with `menu-favorites`:** Recall an adjustable `F-LIST` favorite via `[F]` + `[C]`, then turn plain `MULTI` — adjusts that recalled favorite cleanly.
