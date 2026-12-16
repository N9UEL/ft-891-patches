"""FK handler fixtures from rwjblue/ft-891-firmware-study/data/configuration/v1
at 74e7f6ae43f3d5d3b197432273822bd266babcce. No network or study checkout.
"""

import hashlib
import json
import re
import tomllib
import unittest
from pathlib import Path

FIXTURES = Path(__file__).parent / "fixtures/fk-v1"
FAVORITES = Path(__file__).parents[1] / "patches/menu-favorites"


class FKTests(unittest.TestCase):
    def test_multi_optional_abi_and_shared_allocations(self):
        dial = tomllib.loads((FAVORITES.parent / "idle-multi/patch.toml").read_text())
        main = dial["target"]["main"]
        handler = tomllib.loads((FAVORITES / "patch.toml").read_text())["target"][
            "main"
        ]
        symbols = handler["symbols"]
        marker = symbols["fk_multi_marker"]
        self.assertIn(
            {"address": marker, "hex": b"FKM1".hex(), "expect": "ffffffff"},
            main["bytes"],
        )
        owners = {p["address"]: p["symbol"] for p in main["ptr"] + main["hook"]}
        for offset, slot in (
            (12, "key_bus_multi_hold"),
            (8, "key_bus_f_multi"),
            (4, "multi_turn_call"),
        ):
            self.assertEqual(owners[marker - offset], owners[symbols[slot]])
        api = next(p for p in main["place"] if "fk-multi.s" in p["sources"])
        self.assertEqual(api["address"], symbols["fk_multi_valid"])
        self.assertEqual(api["address"] + 4, symbols["fk_multi_owner"])
        self.assertEqual(
            main["symbols"]["fk_idle"],
            next(p["address"] for p in handler["place"] if "fk-keys.s" in p["sources"]),
        )
        self.assertEqual(main["symbols"]["cat_cmd_buffer"], symbols["cat_cmd_buffer"])
        self.assertEqual(symbols["cat_cmd_param_len"] - symbols["cat_cmd_buffer"], 60)
        self.assertEqual(
            [(a["start"], a["end"]) for a in dial["allocations"]["fram"]],
            [(0x5804, 0x5807)],
        )

    def test_pages_permanent_read_ids_match_action_owners(self):
        # An unavailable action must retain its public identity. This table
        # decodes old records, not picker availability or assignment policy.
        source = (FAVORITES.parent / "softkey-pages/fk-pages.s").read_text()
        identities = re.findall(
            r'\.byte (0x[0-9a-f]+)\s+\.asciz ",([A-Z]+:[A-Z0-9]+);"', source
        )
        self.assertCountEqual(
            [(int(code, 16), value) for code, value in identities],
            [
                (entry["code"], f"{entry['type'].upper()}:{entry['id']}")
                for path in FAVORITES.parent.glob("*/patch.toml")
                for entry in tomllib.loads(path.read_text()).get("actions", [])
            ],
        )

    def test_pinned_inputs(self):
        for name, expected in {
            "actions.toml": "844a514e37bfb378994129d30906ce547b45240275450f26657b508cc50f5cbb",
            "cw-power.json": "0f4875962eb383af55464c9ce0ec7e206e508c9e154fe11b7d4671f8f25855b3",
            "vectors.json": "da588e435571a36e9171cb1dc84f6d92a9406f6046de8c016ab7ee717f8e8c0a",
        }.items():
            self.assertEqual(
                hashlib.sha256((FIXTURES / name).read_bytes()).hexdigest(),
                expected,
                name,
            )

    def test_wire_positions_match_panel_order(self):
        stock = tomllib.loads((FIXTURES / "actions.toml").read_text())["stock"]
        panel = tomllib.loads((FAVORITES / "shift-labels.toml").read_text())
        counts = stock["menu_counts"]
        table = (FAVORITES / "fk.s").read_text().split(".Lcounts:\n")[1].splitlines()[0]
        self.assertEqual([int(n) for n in table.split(".byte")[1].split(",")], counts)
        self.assertEqual(
            [row["id"] for row in panel["menu"]],
            [
                f"{section:02}-{row:02}"
                for section, count in enumerate(counts, 1)
                for row in range(1, count + 1)
            ],
        )
        self.assertCountEqual(
            stock["functions"].values(),
            [row["id"] for row in panel["flist"] if row["id"] != 43],
        )

    def test_cpu_harness_exercises_shared_handler_cases(self):
        vectors = json.loads((FIXTURES / "vectors.json").read_text())
        example = vectors["exchange"]
        preset = json.loads((FIXTURES / example["preset"]).read_text())
        menu = preset["configuration"]["favorites"]["B"]["id"].replace("-", "")
        self.assertEqual(example["change"][0], f"FK01W,FAV,B,MENU:{menu};")
        pairs = re.findall(
            r'\.asciz "(FK[^";]+;)", "(FK[^";]+;)"',
            (FAVORITES / "test_fk.s").read_text(),
        )
        self.assertEqual(
            pairs[:2],
            [(f"FK01C,{i:02};", reply) for i, reply in enumerate(example["resources"])],
        )
        self.assertEqual(
            pairs[3:7],
            [tuple(example[key]) for key in ("probe", "before", "change", "verify")],
        )
        for bank, *_, request, reply in vectors["bindings"]:
            if bank in {"favorites", "plain", "modes", "multi"}:
                self.assertIn((request, reply), pairs)
        blocked = vectors["blocked"]
        self.assertIn((blocked["request"], blocked["error"]), pairs)
        for kind in ("write", "request"):
            self.assertIn((vectors["limits"][kind], "FK01E,RESOURCE;"), pairs)
        # Case folding, framing and the 55-byte rejection happen before dispatch.
        for direction, request, code in vectors["reject"]:
            if (
                direction == "request"
                and request.isupper()
                and request.endswith(";")
                and request.count(";") == 1
            ):
                self.assertIn((request, f"FK01E,{code};"), pairs)
        for request, reply in vectors["transport"]:
            if len(request) <= 54:
                self.assertIn((request.upper(), reply), pairs)
