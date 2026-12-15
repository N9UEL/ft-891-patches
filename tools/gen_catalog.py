"""Refresh the stacking table without rewriting the operator guide."""

from tools.patchbuild import PTR_SIZE, TESTING_LABELS, effective_testing, read_spec
from tools.verify_patches import CATALOG_PATH, discover_patch_dirs


def stacking_table(specs):
    rows = [
        "| Patch | Version | Status | Board: cave bytes | RAM | FRAM | Requires | Conflicts |",
        "| --- | --- | --- | --- | ---: | ---: | --- | --- |",
    ]
    for name, spec in specs.items():
        status, _ = effective_testing(spec)
        boards = []
        for board, target in spec.targets.items():
            sizes = [p.size for p in target.places if p.over == "erased"]
            size = "unsized" if None in sizes else str(sum(sizes))
            boards.append(f"{board.upper()}: {size}")
        ram = sum(c.end - c.start for c in spec.allocations.main_ram)
        fram = sum(c.end - c.start for c in spec.allocations.fram)
        cells = [
            f"[`{name}`]({name}/patch.toml) · [test]({name}/bench-card.md)",
            f"`{spec.version}`",
            TESTING_LABELS[status],
            ", ".join(boards),
            str(ram),
            str(fram),
            ", ".join(spec.requires) or "—",
            ", ".join(spec.conflicts) or "—",
        ]
        rows.append("| " + " | ".join(cells) + " |")
    return "\n".join(rows)


def bus_table(specs):
    rows = [
        "| Consumer | Lifecycle ABI | Slot | Workspace ABI | Owner ID | Max bytes |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
    ]
    for name, spec in specs.items():
        client, lease = spec.lifecycle, spec.workspace
        if client:
            allocation = (
                f"{lease.abi} | {lease.owner_id} | {lease.size}"
                if lease
                else "— | — | —"
            )
            rows.append(
                f"| [`{name}`]({name}/patch.toml) | {client.abi} | {client.slot} | {allocation} |"
            )
    return "\n".join(rows)


def key_bus_table(specs):
    # Derive the seven tables from the provider, not a second address map.
    provider = specs["key-bus"]
    tables = sorted(
        (address, name.removeprefix("key_bus_").removesuffix("_table"))
        for name, address in provider.targets["main"].symbols.items()
        if name.startswith("key_bus_") and name.endswith("_table")
    )
    ends = [base for base, _ in tables[1:]] + [provider.allocations.main_slots[0].end]
    rows = [
        "| Consumer | " + " | ".join(f"`{name}`" for _, name in tables) + " |",
        "| --- |" + " ---: |" * len(tables),
    ]
    for slug, spec in specs.items():
        if "key-bus" not in spec.requires:
            continue
        cells = [f"[`{slug}`]({slug}/patch.toml)"]
        for (base, _), end in zip(tables, ends, strict=True):
            slots = sorted(
                (p.address - base) // PTR_SIZE
                for p in spec.targets["main"].ptrs
                if p.over == "erased" and base <= p.address < end
            )
            cells.append(", ".join(map(str, slots)) or "—")
        rows.append("| " + " | ".join(cells) + " |")
    return "\n".join(rows)


def render_catalog(text):
    specs = {p.name: read_spec(p / "patch.toml") for p in discover_patch_dirs()}
    start = "<!-- catalog:start -->"
    end = "<!-- catalog:end -->"
    before, rest = text.split(start)
    _, after = rest.split(end)
    return (
        f"{before}{start}\n\n{stacking_table(specs)}\n\n"
        f"### MAIN bus consumers\n\n{bus_table(specs)}\n\n"
        f"### Key bus consumers\n\n"
        f"Zero-based indexes in each [key table](key-bus/README.md).\n\n"
        f"{key_bus_table(specs)}\n\n{end}{after}"
    )


if __name__ == "__main__":
    CATALOG_PATH.write_text(
        render_catalog(CATALOG_PATH.read_text(encoding="utf-8")), encoding="utf-8"
    )
