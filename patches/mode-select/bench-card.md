# Mode & Sideband Select 0.1.0 — receive-only checks

Simulator evidence only. Record the build code, manifest, board versions,
starting frequency, mode, VFO and global Menu 11-07. Keep transmit disabled.
Restore those settings after the checks.

- [ ] On 40 m in SSB, hold BAND and release. Click MULTI. Check LSB / AUTO /
  USB with AUTO highlighted. One clockwise MULTI step and a pause should show
  USB on the operating screen. Check 11-07, the other VFO and a restart.
- [ ] Open MODE SELECT without moving or clicking. After three seconds the
  forced sideband must remain. Reopen and click twice: now expect AUTO and LSB.
- [ ] From CW turn the VFO dial to SSB. After 0.5 s check the BFO screen;
  after another 1.5 s expect normal SSB. Repeat with MULTI, then use the VFO
  dial to force the opposite sideband. Check the CW pitch offset unwinds once.
- [ ] Enter BFO with a held MULTI press. Releasing must not accept. Move
  left and right using both knobs. Verify the 0.5 s timeout after movement.
  Tap F to dismiss a pending selection and verify no delayed write.
- [ ] Choose a non-SSB mode by turning MULTI and clicking, then repeat by
  waiting. No BFO screen. Check normal tuning and unshifted MULTI after dismissal.
- [ ] With stock BAND, tap and select a band using each knob. With Band
  Up/Down check tap, FAST+BAND and hold. Check the BFO favorite, if assigned.
