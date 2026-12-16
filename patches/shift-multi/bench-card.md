# Shift MULTI — receive-only bench card

0.4.0 · pending hardware verification. Record build code, MAIN digest,
mode, soft-key page and original settings. Stay in RX. Check Menu 16-01
before and after, even in CW. Don't turn if the preview is unexpected.

- [ ] Upgrade with a known shifted assignment. Hold F without turning;
  check the previous `MLT:` label. No plain assignment should run.
- [ ] In CW activate SPEED, dismiss its value and highlight SPEED in F-LIST.
  Hold F and promptly push MULTI. Check the confirmation beep and grid exit.
- [ ] Dismiss the DNR box but leave DNR selected. Check `MLT:SPD`, turn once, pause, then turn again
  with F held. Check each WPM step. Release F: no list or Menu. A plain turn
  adjusts DNR, not speed. Repeat with Quick Dial and confirm normal handoff.
- [ ] Compare plain turns and MULTI pushes/holds with stock in F-LIST and
  Menu. On a non-adjustable focused slot, a plain turn must not change WIDTH.
- [ ] In numbered Menu browse, check a tap and an unchorded hold of F each
  exit once. On 02-01 hold F and push MULTI, then tap F to exit. Check the
  contrast preview, two-line adjustment and persistence across a restart.
- [ ] With Menu Favorites 1.8, follow the [CAT example](README.md#configure-over-cat).
  Verify `MULTI,002`, unavailable NORMAL, and unchanged monitor level.
- [ ] Restore original settings, soft keys and shifted binding. Record actual
  results separately from simulator evidence in [#70](https://github.com/rwjblue/ft-891-patches/issues/70).
