# Contributing

This repository holds original freestanding C and H8SX assembly patch source, automated host and CPU-simulator tests, bench checklists, and the patch wishlist for the Yaesu FT-891. Once a general-interest patch is hardware-verified, the goal is to upstream it as a pull request to [`fventuri/891flash`](https://github.com/fventuri/891flash).

For the full end-to-end lifecycle from reverse engineering to flashing, see [`ft-891-firmware-study/docs/patch-workflow.md`](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/patch-workflow.md).

## Setup

Use Git, [mise](https://mise.jdx.dev/) and a host C compiler. Run commands from the root of this checkout.

```sh
mise trust
mise install
mise run check
```

`mise run check` runs Python unit tests, all `patches/*/test_host.c` host C unit tests (`mise run test-c`), patch structure and catalog checks (`tools/verify_patches.py --structure-only`), cave/RAM/FRAM/hook collision checks against [`data/upstream-allocations.toml`](data/upstream-allocations.toml), Ruff lint/format checks, and `tools/check_public_files.py` completely offline with no Yaesu firmware or radio required.

To start a new patch with automatically chosen non-overlapping cave/RAM/FRAM addresses and working host + simulator test templates:

```sh
mise run new-patch my-feature --ram-bytes 4 --fram-bytes 4
```

Add a link to `my-feature/README.md` in the operator section of the [catalog](patches/README.md). After adding a spec or changing its footprint, dependencies or targets, regenerate the stacking table:

```sh
mise exec -- python -m tools.gen_catalog
mise run check
```

Edit the prose, not the marked table. [The docs tests](tests/test_docs.py) check relative file links and compare the table with every `patch.toml`. Check the selected ranges against the current [upstream ledgers](https://github.com/fventuri/891flash/blob/main/docs/CAVE_ALLOCATION.md) too: the offline checker only knows the local snapshot.

### Optional H8SX cross-toolchain and CPU simulator

The [study](https://github.com/rwjblue/ft-891-firmware-study) supplies the MIT `h8sx_elf_run` CPU simulator. Clone it next to this repo if needed, or export `FT891_STUDY_DIR` pointing to an existing study root. The runner builds with the host C compiler. You don't need Ghidra, GNU GDB or firmware for these checks:

```sh
git clone https://github.com/rwjblue/ft-891-firmware-study.git ../ft-891-firmware-study
mise -E h8 install
mise -E h8 run verify-all
```

`verify-all` runs the full offline check, links and audits the H8 builds, then runs CPU harnesses. A patch name narrows only the H8 steps. `mise run test-c` always runs **all** host tests. If a spec compiles C and `h8300-linux-gnu-gcc` is missing, build the compiler image once with `docker build -t ft891-h8-cc:16.2.1 - < tools/h8cc.Containerfile` and pass `--gcc-image ft891-h8-cc:16.2.1` to the H8 commands.

## Build one patch

Use a fresh private output directory. The default JSON omits stock bytes. For a local stack supply the [decoded stock images](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/sources.md#decoding-local-main-panel-and-dsp-images), **one per target**. Here `MAIN` and `PANEL` name the two private files.

```sh
OUT=$(mktemp -d)
mise -E h8 run build-patch patches/key-bus/patch.toml --out "$OUT/public.patch.json"
mise -E h8 run build-patch patches/key-bus/patch.toml \
  --image "$MAIN" --stackable --out "$OUT/key-bus.patch.json"
mise -E h8 run build-patch patches/dual-tx-meter/patch.toml \
  --image "$MAIN" --image "$PANEL" --stackable --out "$OUT/dual-tx-meter.patch.json"
```

`--image` checks stock and adds byte preconditions (`expect`). `--stackable` omits the standalone result hash; without images, all preconditions must already be known. Build required patches separately and select them together. For an ordinary single-patch verification build omit `--stackable`, not the stock input.

## Dual-MCU acceptance tests (running locally requires your own stock firmware)

Every patch needs a `test_acceptance.py` suite. Once a patch passes `verify-all`, you can run full-firmware behavioral acceptance tests (`patches/<name>/test_acceptance.py` and `tests/acceptance/test_*.py`) on `ft-891-firmware-study`'s dual-MCU simulator (`RadioSim`) using `tools/acceptance.py`'s `RadioTestCase` harness (`tap`, `hold`, `chord`, `long_hold`, `turn_multi`, `ptt`, `cat`, `power_cycle`, `wait_until`, plus `assert_softkeys`, `assert_sub_line`, `assert_toast`, `assert_in_menu`, `assert_dual_tx_meter`, `assert_fram`, `assert_lcd_changed`):

```sh
mise -E h8 run test-acceptance --zip /path/to/FT-891_Firmware_Update_2022_12.zip
# Or filter to one patch:
FT891_STOCK_ZIP=/path/to/FT-891_Firmware_Update_2022_12.zip mise -E h8 run test-acceptance softkey-pages
```

For the Recommended Pack, [set up the pinned `rwjblue/891flash` checkout](README.md#include-the-community-patches) first. To repin, update the revision and raw patch SHA-256 values in [data/891flash.toml](data/891flash.toml), recheck the upstream allocation ledger and run both full acceptance and `bench-kit` against that revision. The tools accept a checkout or its `patches/` directory. An explicit `--flash-dir` takes precedence over `FT891_FLASH_DIR`; neither falls back to another source on failure.

Each patch stack cold-boots once and restores from an in-memory board snapshot before every test method for fast, isolated runs, and multi-suite runs execute across CPU cores in parallel by default (`--jobs auto` / `-j 1` to serialize). Default `mise run check` never requires Yaesu firmware (it runs offline harness tests in `tests/test_acceptance_harness.py` instead). On this repository's own branches and `main`, the `Dual-MCU Acceptance` workflow job runs automatically when the read-only `FT891_STOCK_TOKEN` secret is configured, and skips cleanly on external fork PRs.

## Patch directory layout

Place each patch in its own directory under `patches/<name>/`:

```text
patches/
  <name>/
    README.md       # What it does, cave/RAM/FRAM footprint, bench status
    patch.toml      # Target board/release, cave places, hooks, stock symbols
    entry.s         # Minimal H8SX trampoline preserving caller registers and CCR
    feature.c       # Original freestanding C99 logic (no .data/.bss/libgcc)
    feature.h
    test_host.c     # Fast host C unit tests for pure logic
    test_sim.s      # H8SX CPU simulator harness (study’s h8sx_elf_run)
    test_acceptance.py  # Required dual-MCU acceptance tests (RadioTestCase)
    bench-card.md   # Step-by-step on-radio verification checklist
```

## Non-redistribution & allocation rules

- Never commit Yaesu firmware (`.zip`, `.sfl`, `.dat`, `.bin`), manuals, disassembly, Ghidra projects, or decompiled C exports.
- Check [`fventuri/891flash`](https://github.com/fventuri/891flash)'s flash-cave, scratch-RAM, and FRAM ledgers before choosing addresses so patches remain stackable.
- Keep `build-patch --image` and `--stackable` outputs outside every Git/jj checkout. Choose a fresh output path or explicitly pass `--overwrite` to replace a previous build.
- Do not publish either private form of JSON here. Submit original sources, specs and tests. The [891flash patch format](https://github.com/fventuri/891flash/blob/main/docs/CREATING_A_PATCH.md) describes the upstream preconditions separately.

## Changelog

This project ships directly from `main`. No releases or `[Unreleased]` section. For each meaningful change add **one file only** under [changelog/](changelog/), for example `changelog/2026-12-12/softkey-page-indicator.toml`:

```toml
section = "Changed"
summary = "The screen now shows which soft-key page is active."
mods = ["softkey-pages"]
```

- Use today’s calendar date and a descriptive lowercase slug with hyphens. No counter or PR number. Choose `Added`, `Changed` or `Fixed`. Describe the outcome on one line. Optional PR links go in a separate `links = ["https://…"]` array. If a same-day follow-up replaces the same note, edit just that file and keep both links.
- Always specify `mods`: one or more exact [catalog IDs](https://github.com/rwjblue/ft-891-firmware-study/blob/main/sim/web/catalog.js), `["*"]` alone for all operators, or `[]` for the human log only (including tooling, non-catalog work and automatic `build-version` / `panel-relay` components). The decoder never guesses from new summaries.
- Give each operator outcome one home across both repos: patches owns patch behavior; the study owns distinct website, eligibility and safety changes. A matching bundle announcement, test report or incidental mention uses `mods = []`. Split independent outcomes; list multiple IDs only for a real interaction. Keep separate improvements even on the same day.
- Run `mise run changelog` offline to validate and print the full log as Markdown: newest day first, then Added / Changed / Fixed, historical entries followed by notes in filename order. Don’t commit the output. `mise run check` also validates notes.
- **Cutover:** [CHANGELOG.md](CHANGELOG.md) stays as history. Already-open PRs can keep their Markdown bullets, even on a day with fragments. Don’t copy a bullet into a fragment too. New work uses only fragments.

Use the directory name beside `patch.toml` or a pinned community ID from [the recommended files](data/891flash.toml) without the `ft891_` prefix. The [study](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/build-version-spec.md#changelog-inputs) checks the final list against the shipping catalog. For the first operator-facing change, send the study maintainer the merged revision, mod ID and expected summary to verify with the matching bundle. Don’t generate an index or update a site pin for routine notes.
