# S-Meter Hold (MAIN 01-10)

When you transmit, see the peak S-meter reading from the last five seconds of receive for up to five seconds. No controls, PANEL changes or FRAM. Simulator only.

Build with [Badge Bus](../badge-bus/README.md) and Display Bus 0.2.
Client slot 1 asks for PK over S7, or S9 over +10. With room for only
one label you see S7 or +10. If there is no space or no sample, nothing
is shown. This is a reminder of the indicated peak, not a signal report.

The normal RX meter call at 0x2B3DA supplies the same byte as the live
bar, including FM. Round it to 98 columns, then the nearest indicated
unit or 10 dB step (S0 at zero, +60 maximum). Use 50 maxima of 100 ms
each; the oldest sample can age out up to one bucket early. Wait 100 ms
for RX recovery. Reset on retune, mode or VFO change or leaving the
operating screen. The 0x15C6 observer uses the stock elapsed delta and
freezes the peak on display TX, including split. A hidden badge still
expires. Returning to RX starts a new history.

MAIN code: 608 bytes at `0x4D500`. Volatile state: 64 bytes at `0xFF8F50`.

Suggested by Sebastián Delmont (KI2D). [Issue #144](https://github.com/rwjblue/ft-891-patches/issues/144) · [Checks](bench-card.md)
