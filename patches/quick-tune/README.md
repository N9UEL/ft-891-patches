# Quick Tune (`quick-tune`)

**Quick Tune 2.0 is simulator-only.** It replaces the **F + A/B** shortcut
with **MODS → QTUNE**. The [2026-12-13 radio check](../../docs/bench-2026-12-13.md)
covered 1.0 only. It does not qualify this version or the new UI.

## Requesting a carrier

**Pressing MULTI on QTUNE requests transmission immediately.** There is no
confirmation screen. Check the frequency and mode before opening F-LIST.
In SPLIT, check the transmit VFO separately. Always use a rated 50 Ω dummy
load or matched antenna.

Tap **F** through F-LIST to **MODS**. Turn MULTI to highlight **QTUNE**.
Highlighting alone does nothing, and MODS remembers the cursor until restart.
Press MULTI once. The grid closes and Quick Tune checks for idle RX and an
allowed transmit frequency. A rejected request is not queued for later.

Quick Tune requests a CW carrier at the lower of 5 W and the active power
setting, shows SWR and leaves the operating mode alone. Holding or releasing
the opening press does not restart the timer. Press MULTI again to stop.

## How to cancel a tune

Tap **CLAR** to stop. In the simulator the request times out after 1,000
pulses of 10 ms each. These inputs also cancel it:

- Any front-panel key press. Prefer `[CLAR]` or MULTI: upstream `bandupdown` can still act on `[FAST]` or `[BAND]` release.
- Any movement of the main VFO tuning dial
- Mic PTT, MOX, CW key/paddle, rear-panel TX-REQ/DATA PTT, or CAT `TX1;`
- High-SWR flag (≥ 5.0:1 for six consecutive 10 ms ticks; requires `adc_fwd_power_raw >= 10`) or hardware SWR/PLL alarm
- ATAS-120A, FC-50, or Service Alignment activation, or sequencer lockout

## What the patch checks

- **Band check:** Calls stock `tx_band_check_update()` before keying. The simulated out-of-band case rejects the request. This is not a check of your operating privileges.
- **Settings:** The [acceptance tests](test_acceptance.py) check that tuning preserves FRAM, operating mode, power and meter selection. Stock F-LIST navigation can save the last real page before you select QTUNE. In SPLIT the band check uses the TX VFO and restores the RX working record.
- **Power during teardown:** An abort cancels only the tune request. Another TX source can keep the radio keyed. The patch keeps requesting the power cap until the sequencer is idle, RF gate is low and TX indication has cleared.
- **Coax bias:** The patch does not command the ATAS motor DAC. That does not establish the voltage at the connector. Verify it independently before connecting other equipment.

## Stacking & compatibility

- **Requires:** MAIN 01-10, [Function Pages](../function-pages/README.md) 0.4, [Key Bus](../key-bus/README.md) 1.1 and [Lifecycle Bus](../lifecycle-bus/README.md). No PANEL patch, scratch lease or saved settings. Build together from stock, not on top of Quick Tune 1.0.
- With [`dual-tx-meter`](../dual-tx-meter/README.md), Quick Tune sets `panel_meter_mode_byte` (`0xFF2C2E`) to SWR before the meter routine runs at `0x022F94`. The top meter shows SWR and Page 4 shows PO. Check actual power with an external meter.
- `bandupdown` 1.1 intercepts FAST and short BAND releases at `0xCE82` but lets the stock dispatcher time a BAND hold. Quick Tune checks both keys in the debounced matrix. Test the exact combination separately.

## Technical details

| Resource | Address / Size | Purpose |
| --- | --- | --- |
| MAIN code and labels | 528 B at `0x42500`; 380 B at `0x4A000` | [Carrier and meter hooks](entry.s); [selection and start guards](tool.s). New space is provisional. |
| Function Pages | `0x49004` (tool 1) | SELECT closes F-LIST before RUN_RX checks whether to start. |
| Key Bus | `0x402A4` (modal 1) | Cancel on a new press or chord. No shortcut registration. |
| MAIN stock hooks | `0x02E670`, `0x02BC42`, `0x02B3FA`, `0x022F5A` (4 × 4 B `jsr`) | Sequencer poll (`tx_poll_data_ptt`), 5 W cap (`tx_power_cap_10w_for_tuner`), SWR bar (`meter_select_tx_display`), SWR badge (`panel_format_function_label`) |
| MAIN scratch RAM | `0xFF9030`–`0xFF9035` (6 B) | 2 B cold-boot `'QT'` magic (`0x5154`), 2 B 10 ms countdown (1000 ticks), `qt_active` (0 idle, 3 requested, 2 locked), `qt_enc1_snap` |
| External SPI FRAM | `0 B` | — |

## Build & verify

After [toolchain setup](../../CONTRIBUTING.md#optional-h8sx-cross-toolchain-and-cpu-simulator), run `mise -E h8 run verify-all function-pages quick-tune` from the repo root. See [private builds](../../CONTRIBUTING.md#build-one-patch) and [the bench card](bench-card.md).
