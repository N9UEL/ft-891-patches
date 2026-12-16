# Quick Tune (`quick-tune`)

**Quick Tune 2.3 is simulator-only.** It adds optional plain keys for
**MODS → QTUNE** (which replaced **F + A/B**). The [2026-12-13 radio
check](../../docs/bench-2026-12-13.md) covered 1.0 only. It does not qualify
this version or the new display.

## Requesting a carrier

**Pressing MULTI on QTUNE requests transmission immediately.** There is no
confirmation screen. Check the frequency and mode before opening F-LIST.
In SPLIT, check the transmit VFO separately. Always use a rated 50 Ω dummy
load or matched antenna.

Tap **F** through F-LIST to **MODS**. Turn MULTI to highlight **QTUNE**.
Highlighting alone does nothing, and MODS remembers the cursor until restart.
Press MULTI once. The grid closes and Quick Tune checks for idle RX and an
allowed transmit frequency. A rejected request is not queued for later.

With [Soft-key pages 1.1](../function-pages/README.md#assign-mods-or-a-tool-to-a-plain-key),
hold a letter on QTUNE to assign it, then hold F to exit. **Pressing the
assigned letter on idle RX requests transmission immediately**, just like
pushing MULTI on the tool. Don't press it to preview the assignment.

Quick Tune requests a CW carrier at the lower of 5 W and the active power
setting and leaves the operating mode alone. `TUNE 7s`, for example, shows
whole seconds remaining, rounded up from the existing carrier timeout. The
banner temporarily covers part of the main frequency readout, not the SWR bar.
Holding or releasing the opening press does not restart the timer. Press
MULTI again to stop. A low SWR reading does not stop the request early.

## How to cancel a tune

Tap **CLAR** to stop. In the simulator the request times out after 1,000
pulses of 10 ms each. These inputs also cancel it:

- Any front-panel key press. Prefer `[CLAR]` or MULTI: upstream `bandupdown` can still act on `[FAST]` or `[BAND]` release.
- Any movement of the main VFO tuning dial
- Mic PTT, MOX, CW key/paddle, rear-panel TX-REQ/DATA PTT, or CAT `TX1;`
- High-SWR flag (≥ 5.0:1 for six consecutive 10 ms ticks; requires `adc_fwd_power_raw >= 10`) or hardware SWR/PLL alarm
- ATAS-120A, FC-50, or Service Alignment activation, or sequencer lockout

When the screen is free, `TIMEOUT` means the request expired, `CANCEL` means
it was stopped by a control, and `INTERRUPT` means another TX source took
priority. `STOPPED` is the fallback for other stops, such as a protective
interlock. Stock overlays (including `Hi-SWR` and `WAIT`) take priority. These
messages last at most about 1.5 seconds and describe **only the Quick Tune
request**. They do not tell you the radio is receiving, that the load is
matched, or how much power is coming out.

## What the patch checks

- **Band check:** Calls stock `tx_band_check_update()` before keying. The simulated out-of-band case rejects the request. This is not a check of your operating privileges.
- **Settings:** The [acceptance tests](test_acceptance.py) check that tuning preserves FRAM, operating mode, power and meter selection. Stock F-LIST navigation can save the last real page before you select QTUNE. In SPLIT the band check uses the TX VFO and restores the RX working record.
- **Power during teardown:** An abort cancels only the tune request. Another TX source can keep the radio keyed. The patch keeps requesting the power cap until the sequencer is idle, RF gate is low and TX indication has cleared.
- **Coax bias:** The patch does not command the ATAS motor DAC. That does not establish the voltage at the connector. Verify it independently before connecting other equipment.

## Stacking & compatibility

- **Requires:** MAIN 01-10, [Function Pages](../function-pages/README.md) 0.5, [Key Bus](../key-bus/README.md) 1.1, [TX Bus](../tx-bus/README.md) 0.4, [Display Bus](../display-bus/README.md) 0.1 and [Lifecycle Bus](../lifecycle-bus/README.md). The countdown and stop feedback use the stock PANEL. No PANEL patch, scratch lease or saved settings of its own. Build together from stock, never over an earlier Quick Tune.
- With [`dual-tx-meter`](../dual-tx-meter/README.md), Quick Tune sets `panel_meter_mode_byte` (`0xFF2C2E`) to SWR before the meter routine runs at `0x022F94`. The top meter shows SWR and Page 4 shows PO. Check actual power with an external meter.
- `bandupdown` 1.1 intercepts FAST and short BAND releases at `0xCE82` but lets the stock dispatcher time a BAND hold. Quick Tune checks both keys in the debounced matrix. Test the exact combination separately.

## Technical details

| Resource | Address / Size | Purpose |
| --- | --- | --- |
| MAIN code and labels | 466 B at `0x4A000` + 8 B descriptor at `0x49E08` | [Modal key and meter hooks](entry.s), [MODS selection](tool.s), [operating text](display.s). |
| Function Pages | `0x49004` (tool 1) | SELECT closes F-LIST before RUN_RX checks whether to start. |
| Key Bus | `0x402A4` (modal 1) | Cancel on a new press or chord. Soft-key pages handles assigned keys. |
| MAIN stock hooks | `0x02B3FA`, `0x022F5A` | SWR bar and badge. Display Bus slot 1 (`0x44304`) adds the top-center banner after stock and Favorites overlays. |
| MAIN scratch RAM | 0 B | [TX Bus](../tx-bus/README.md) owns the request and notice state, sequencer and power hooks. |
| External SPI FRAM | `0 B` | — |

## Build & verify

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator), run `mise -E h8 run verify-all function-pages tx-bus quick-tune` from the repo root. See [private builds](../../CONTRIBUTING.md#build-one-patch) and [the bench card](bench-card.md).
