# Function pages verification

Simulator only. Do not install the synthetic subscribers on a radio.

- Run `mise -E h8 run verify-all key-bus function-pages` with the study available.
- Supply your own verified stock archive via `FT891_STOCK_ZIP` and run
  `mise -E h8 run test-acceptance function-pages key-bus`. Check empty,
  sparse and full grids; compare cursor positions and FRAM writes. The
  fixtures are linked only into the in-memory image.
- Before adding live tools, verify every handoff, rejection and busy state.
  Cover simultaneous key edges, timeout in a held gesture, loss of RX and
  all stock popups. Recheck against community builds and physical allocation
  ledgers. No hardware or RF procedure is part of this prototype.
