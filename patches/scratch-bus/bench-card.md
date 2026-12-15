# Scratch bus: simulator checks only

No feature migration or physical test is authorized by this card.

- Run `mise -E h8 run verify-all lifecycle-bus scratch-bus`. Check the
  host reference model, H8 guard words, poisoned payload, sizes, invalid
  owners, contention, timeout, duplicate finish, stale confirmations,
  same-owner reacquisition, generation exhaustion and stack balance.
- Run `mise -E h8 run test-acceptance --zip "$ZIP" lifecycle-bus scratch-bus`
  using the [local simulator](../../CONTRIBUTING.md). [probe.s](probe.s)
  exists only in an in-memory test image. It takes a lease, lets it expire,
  confirms cleanup, changes owner, requests global cancellation and tests
  delayed access. A final lease holds a 96-byte sentinel during stock UI
  activity. The probe uses slot 1, code at 0x48800 and four test-only bytes
  [0xFF90FC, 0xFF9100). None are production reservations.
- Still needed before migration: per-access write tracing, real consumer
  abort/cleanup proofs, interrupt stack measurements, alternate reset and
  wake tests, warning and link-loss behavior. End-state checks cannot rule
  out a transient overwrite. Never treat timeout as proof of cleanup.
