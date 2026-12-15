# Development changelog

Generated from [dated notes](changelog/). [How to contribute](CONTRIBUTING.md#changelog).

## 2026-12-14

### Added

- Test an optional MODS page after the last enabled F-LIST page in the simulator. Key Bus 1.1 handles MULTI turns, repeats and releases. Profiles registers PROFL. [#112](https://github.com/rwjblue/ft-891-patches/pull/112) [#118](https://github.com/rwjblue/ft-891-patches/pull/118)
- Test shared MAIN lifecycle callbacks and an exclusive 96-byte workspace in simulation. The link audit rejects callbacks outside the dispatcher’s range.
- Replay synthetic SWR traces on MAIN and PANEL in RadioSim. Turn MULTI to inspect the readings and check that an interrupted session discards the trace. There’s no radio entry point or transmission. [#110](https://github.com/rwjblue/ft-891-patches/pull/110) [#114](https://github.com/rwjblue/ft-891-patches/pull/114) [#115](https://github.com/rwjblue/ft-891-patches/pull/115) [#116](https://github.com/rwjblue/ft-891-patches/pull/116)

### Changed

- Write dated TOML notes for operators or developers. The nightly workflow pushes both generated Markdown views to main when they change.

## 2026-12-13

### Changed

- Shard dual-MCU acceptance across two runners and skip the stock suite for documentation-only changes.
- Track radio results by major and minor version. The 1.0.0 observations include a Quick Tune wattmeter check and live editing of all six power settings with Menu Favorites. <https://github.com/rwjblue/ft-891-patches/blob/main/docs/bench-2026-12-13.md>

## 2026-12-12

### Added

- The MAIN-only trial recorded file hashes and partial checks of Shift, favorites, page changes and filter recall. MULTI was inconclusive, and holding BAND stepped on release. <https://github.com/rwjblue/ft-891-patches/blob/main/docs/bench-2026-12-12.md> [#70](https://github.com/rwjblue/ft-891-patches/issues/70) [#73](https://github.com/rwjblue/ft-891-patches/issues/73)
- On one FT-891, 0CC-000QC7 showed MODE SELECT on a BAND hold, filter recall, Shift favorites, page changes and meter displays. No manifest was saved, so the observations cannot identify exact patch files or establish meter accuracy. <https://github.com/rwjblue/ft-891-patches/blob/main/docs/bench-2026-12-12.md#paired-main-and-panel>
- The buffered PANEL relay changes forwarding in MAIN only. Simulator checks show why even a valid erase map cannot identify the active relay or predict long replies. [#83](https://github.com/rwjblue/ft-891-patches/issues/83) [ft-891-firmware-study#215](https://github.com/rwjblue/ft-891-firmware-study/issues/215)

### Changed

- Generate the stacking reference from patch specifications so reported flash, RAM and FRAM use follows the actual allocations.

## 2026-12-11

### Added

- Build separate stock, UI, profile, Quick Tune and ATAS candidates outside the checkout, with checksums, rollback instructions and simulated mixed-board boots. [#53](https://github.com/rwjblue/ft-891-patches/issues/53) [#50](https://github.com/rwjblue/ft-891-patches/issues/50)
- Version 2 profile slots protect settings with a checksum and preserve calibration, CAT and display settings during recall. [#51](https://github.com/rwjblue/ft-891-patches/issues/51)
- Check power limiting through abort and overlapping transmit requests, including the SPLIT receive VFO restore. [#43](https://github.com/rwjblue/ft-891-patches/issues/43)
- Run per-patch and combined acceptance suites on simulated MAIN and PANEL with isolated snapshots, watchdog checks and LCD, CAT and FRAM assertions.
- Generate distinct Menu and F-LIST labels and register Shift preview handlers through the shared key bus.

### Changed

- Run patch ELF tests on the study’s MIT H8SX simulator without maintaining a separate patched simulator build.
- Export allocation claims in stackable builds and check upstream hook collisions. Keep image-backed output outside version control, even when overwriting.

## 2026-12-10

### Added

- Compile patch specs to 891flash JSON, scaffold new patches and audit linked hooks, branch ranges, allocation sizes and cross-patch overlaps. [#7](https://github.com/rwjblue/ft-891-patches/pull/7) [#9](https://github.com/rwjblue/ft-891-patches/pull/9) [#11](https://github.com/rwjblue/ft-891-patches/pull/11) [#12](https://github.com/rwjblue/ft-891-patches/pull/12)
- Key Bus lets patches share key dispatch through reserved pointer slots. The compiler and allocation checker now track those slots, dependencies and conflicts. [#14](https://github.com/rwjblue/ft-891-patches/pull/14) [#15](https://github.com/rwjblue/ft-891-patches/pull/15) [#17](https://github.com/rwjblue/ft-891-patches/pull/17)
