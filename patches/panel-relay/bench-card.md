# `panel-relay` · proposed external checks only

**Not performed. Stop here without separate hardware approval.** This card
ends at inquiry. No PANEL erase, programming, checksum trial, read command,
stock PANEL restore, DSP operation or TX. No case opening, probe or extra
test equipment. Use the applicable Yaesu instructions for the exact radio,
mode keys, PGM switch and power sequence. Never change PGM under power.

This is staging advice for the historical, unembedded [#81 comparison](README.md#review-fingerprints),
not a Web Flasher prerequisite or board restriction. The hashes and totals
below apply only to that pair, not to automatic web builds. For a different
baseline or candidate, review its own digests and recovery plan first.

## A · Prepare a way back before changing MAIN

- [ ] Confirm December 2022 MAIN `01-10`, stock PANEL `01-01` and DSP `02-05`.
  Reconcile the actual last verified MAIN with the [review fingerprints](README.md#review-fingerprints),
  not a build code. If it isn't `c6c66ad1…`, **stop and re-plan**.
- [ ] Keep the verified official archive, stock MAIN `ce63d753…`, exact
  pre-test MAIN `c6c66ad1…`, full hashes, the tested independent MAIN
  recovery tool and instructions available locally. Check two private FRAM
  captures and record settings; reinstalling code doesn't restore them.
- [ ] Ensure stable DC and USB, no competing serial software, no other
  radios attached. Verify normal CAT `ID0650;` on the Enhanced interface,
  controls and display. Confirm the direct MAIN PGM procedure and a fresh
  **inquiry-only** MAIN session work, then return to normal. No write just
  to test recovery. The loader identification alone can't tell the boards
  apart. Stop on any doubt, missing backup or unstable connection.

## B · Qualify MAIN independently, if authorized

- [ ] Use only `installed-relay.bin` (`89cc520c…`), rebuilt and checked in
  full per the guide. It isolates the relay from unrelated patch upgrades.
  For this check, update MAIN first in direct PGM mode. Require every
  acknowledgement, expected total `0x05F36641` (raw `0x03F56641`) and
  byte-for-byte readback of all 393,216 bytes matching the candidate.
- [ ] Once definitely idle, return to normal per the manual. Cold-start
  twice. Confirm normal display and keys, receive operation, tuning, soft
  keys, CAT ID and power-off against the baseline. Watch for resets, stalls
  or changed settings. **Pause here for bench review** before deciding on
  a separate non-erasing inquiry.

## C · Only after MAIN passes and a separate inquiry decision

- [ ] Use the standalone **`ft891inspect PORT`** from
  [`553a81a8`](https://github.com/rwjblue/891flash/blob/553a81a8b29e37edca0042b5fefcda8c69a3e509/cmd/ft891inspect/main.go)
  on the previously identified Enhanced port in a **fresh PANEL boot**.
  No firmware argument. After sync its allowlist covers only device `20`,
  programming unit `27`, User MAT `25` and block map `26` (hex). The
  native `ft891flash --panel --dry-run` at that pin also requests the map;
  prefer the inspector, which has no writer. The [hosted short dry run](https://github.com/rwjblue/ft-891-firmware-study/pull/231)
  skips `26`; it cannot count. Offline preflight doesn't contact the loader.
- [ ] Require a clean exit, `4C03R5F61653R`, 128-byte unit, one inclusive
  `0x000000..0x05ffff` MAT, **117/117** bytes, two-byte length, 14 exact
  contiguous ranges (8 × 4 KiB, 1 × 32 KiB, 5 × 64 KiB) and valid checksum.
  Record counts, geometry, elapsed and first/last host-read times privately.
  They aren't wire timing. The inspector doesn't certify absence of trailing
  traffic or [identify the running relay](identification.md). Keep each
  result separate; don't join fragments across boots or carry a pass
  forward into another operation.
- [ ] Require **ten consecutive independent passes**. One inquiry per fresh
  boot; exit to normal and confirm display and CAT each time. Stop on the
  first timeout, short or anomalous reply, inconsistent identification,
  unexpected reset or other discrepancy. No retry in place, no switching
  paths or targets to turn a failure into a pass.
- [ ] Stop even after ten passes. Review results before any further work.
  `26` geometry doesn't qualify programming-state `52` support, 1,030-byte
  replies, the PANEL total, physical recovery or permission to erase.

## Stop and restoration

If erase or writing might still be active, **leave power and USB connected**.
Don't reset, retry, move the switch or change verification modes. Save the
stage and diagnostics privately. For uncertain state, failed write or
verification, power trouble or unreachable loader, follow the
[recovery guidance](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/recovery.md)
and seek qualified help. Don't improvise a rollback.

For a separately approved return to baseline when definitely idle and safe,
use direct MAIN recovery with the verified pre-test MAIN (or official stock
MAIN if restoring stock). Require the corresponding complete verification
and normal-mode checks again. MAIN recovery doesn't need a working MAIN
application in principle; PANEL forwarding does. Restoring MAIN neither
repairs PANEL nor guarantees recovery.
