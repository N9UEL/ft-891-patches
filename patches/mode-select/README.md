# Mode & Sideband Select (`mode-select`)

**0.1.0 · MAIN 01-10 · Simulator tested only.** Requires [Key Bus](../key-bus/README.md)
1.1 or newer. Works with stock PANEL and DSP. No favorite or key assignment needed.

## Pick a mode

Hold **BAND** until MODE SELECT appears, then release it. Turn the **main VFO
dial or MULTI**. Click **MULTI** to choose the highlighted mode, or pause for
half a second. You can change knobs mid-selection. If you just open the picker
and leave it alone, it closes after three seconds without changing anything.

Choosing **SSB** opens a second screen, **SSB BFO GLOBAL**. It always starts
on **AUTO**, even if you previously forced a sideband. Click MULTI or wait
1.5 seconds to accept AUTO. Turn one step left to force **LSB**, one right to
force **USB**. After turning, click MULTI or wait half a second to accept.

| Starting point | After holding BAND |
| --- | --- |
| CW → ordinary SSB | Turn to SSB, then wait two seconds or click MULTI twice. |
| CW → forced USB | Turn to SSB. Click or wait for BFO. Turn right one step. Click or wait. |
| Already in SSB → forced LSB | Click MULTI, turn left one step, click MULTI. |
| Already in SSB → AUTO | Click MULTI twice. |
| CW → AM | Turn to AM. Click or wait. No second screen. |

**This changes Menu 11-07 for both VFOs and all bands.** A fixed sideband
survives band changes and power cycles. Selecting SSB again and letting AUTO
time out **replaces** that override. The [Favorites](../menu-favorites/README.md)
BFO editor still works and shows the saved choice. CAT mode and DATA, CW and RTTY
sideband settings haven't changed.

## Pick a band

When BAND SELECT is available, tap BAND and use either knob. Click MULTI or
wait to accept. With Band Up/Down installed, tapping BAND still steps up and
FAST+BAND still steps down instead of opening that picker.

## Implementation and verification

Key Bus modal slot 5 handles MULTI down; turn slot 2 shares the stock direction
flag. MAIN redirects MODE SELECT opening, dial steps, the popup clock and the
mode frame. The stock PANEL draws a three-cell grid. One byte at `0xff908f`
holds the picker phase or pending selection, not a saved preference.
No new FRAM allocation. Only a validated final selection changes 11-07. Apply
the SSB mode before changing BFO so the CW pitch offset unwinds on the original
sideband. See [patch.toml](patch.toml) for addresses.

Run `mise -E h8 run verify-all mode-select`, then the [dual-MCU tests](../../CONTRIBUTING.md#dual-mcu-acceptance-tests-running-locally-requires-your-own-stock-firmware)
with filters `mode-select recommended_pack`. Follow the [receive-only bench card](bench-card.md)
for physical confirmation. Tracking: [#141](https://github.com/rwjblue/ft-891-patches/issues/141).
