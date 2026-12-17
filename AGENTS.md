# FT-891 patches

commit-message-default: auto

## Verification and CI

- Run `mise run check` before committing or opening a PR. Default checks and tests must pass offline without Yaesu firmware or a radio.

## Public-file and non-redistribution rules

- Commit original C/assembly patch source, `patch.toml` specs, tests, bench cards, and docs only. Never commit Yaesu firmware (`.zip`, `.sfl`, `.dat`, `.bin`), manual PDFs or verbatim manual text, disassembly listings, Ghidra projects (`.gpr`/`.rep`), or decompiled C exports.
- `tools/check_public_files.py` runs inside `mise run check` and rejects `private/`, `work/`, `build/`, any `decomp/` directory, `*.rep`, and binary/vendor extensions.
- Keep patches small and original (hook stock addresses and call stock routines by address rather than lifting/copying stock routines or tables from private decompilation).

## Allocation and upstreaming hygiene

- Coordinate flash caves, scratch RAM, and external FRAM allocations against [`fventuri/891flash`](https://github.com/fventuri/891flash) (`docs/cave_main.tsv`, `docs/cave_panel.tsv`, `docs/ram_main.tsv`, `docs/fram.tsv`) before picking addresses so patches stack cleanly.
- Use [rwjblue/ft-891-firmware-study](https://github.com/rwjblue/ft-891-firmware-study) for firmware maps, H8SX simulation, and `build-patch` (`docs/patch-workflow.md`). Never flash a radio from this repo; apply and flash via `891flash`.

## Getting a mod onto the website

A merge here does not update ft891.n1rwj.com. A patch merge does not require a
corresponding website PR. By default, leave merged changes for an explicitly
requested publication batch in `ft-891-firmware-study` rather than opening a
publication PR for each patch.

Follow the study's
[patch-to-site checklist](https://github.com/rwjblue/ft-891-firmware-study/blob/main/docs/publishing-mods.md)
when creating a mod, changing its controls or dependencies, or publishing a
bundle. Include the catalog ID in the operator note when the matching web
update will ship. Keep simulator fixtures separate from installable patches.
Verify the deployed bundle, guides and decoder before calling it published.

## Changelog

- Follow [Contributing](CONTRIBUTING.md#changelog). Edit only `changelog/YYYY-MM-DD/descriptive-slug.toml`. Fold same-day fixes into one note per feature and audience, keeping relevant links. Both Markdown logs are generated.
- Use `audience = "operator"` for changes to choosing, installing or using firmware and specify `mods` (catalog IDs, `["*"]` for everyone, `[]` outside the decoder). Use `audience = "developer"` for meaningful research or tooling changes. Skip housekeeping. Both logs are public.
- Run `mise run changelog --all` to validate and review both audiences.
