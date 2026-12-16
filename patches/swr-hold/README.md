# SWR Hold (MAIN 01-10)

See the highest valid indicated SWR for ten seconds after returning to receive, regardless of the selected meter. No controls, PANEL changes or FRAM. Simulator only.

Build with [Badge Bus](../badge-bus/README.md), Display Bus 0.2 and
[SWR Meter](../swr-meter/README.md). Badge slot 0 requests SWR over 1.5
or just 1.5 if only one row fits. Coverage doesn't pause the timer. A new
transmission, a manual retune, mode or VFO change or restart clears it.
No valid reading means no badge. This is not a calibration or protection tool.

The normal TX meter call at 0x2B3F6 follows acquisition of both detector
bytes. Ignore the first 30 ms of a continuous gate, full-scale inputs,
low forward power, missing correction and corrected reverse overflow.
Use the shared Q7 ratio floor, saturating valid high readings at 9.9.
A hardware fault, tuner session or service mode cancels collection.
HI-SWR retains display priority; the warning alone does not erase a peak. The
settling guard is a simulator policy, not evidence of detector settling.
0x15C2 observes the sequencer and the elapsed scheduler delta, not PTT
or frame counts. The RX identity stays unchanged across split TX.

MAIN code: 520 bytes at `0x4D200`. Volatile state: 10 bytes at `0xFF8F44`.

Suggested by Sebastián Delmont (KI2D). [Issue #143](https://github.com/rwjblue/ft-891-patches/issues/143) · [Checks](bench-card.md)
