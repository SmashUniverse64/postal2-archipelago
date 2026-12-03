"""Run with python apworld/test_hint_names.py.

Load the data-only modules without requiring an installed Archipelago runtime.
"""

import importlib
from pathlib import Path
import sys
import types
import unittest


PACKAGE = "_postal2_hint_tests"
package = types.ModuleType(PACKAGE)
package.__path__ = [str(Path(__file__).parent / "postal2")]
sys.modules[PACKAGE] = package
hints = importlib.import_module(f"{PACKAGE}.hint_names")
data = importlib.import_module(f"{PACKAGE}.data")
tracker = importlib.import_module(f"{PACKAGE}.tracker")


class HintNameTests(unittest.TestCase):
    def test_place_extraction(self):
        cases = {
            "More Glock Ammo Secret Passage Shelf Left": "Secret Passage Shelf Left",
            "Even More Molotovs Northeast Hill": "Northeast Hill",
            "The Last Machine Gun Ammo North Yard": "North Yard",
            "Thirty-Third Cash Bank Vault Left Shelf": "Bank Vault Left Shelf",
            "Dog Treat Box Cache Room before Tora Bora": "Cache Room before Tora Bora",
            "Another Dog Treat Clinic Roof": "Clinic Roof",
            "Gary Autobiography Restroom Lot": "Restroom Lot",
            "Radar Plugin behind Police Parking Dumpster": "Police Parking Dumpster",
            "More Krotchy Grenades West Parking": "West Parking",
            "Shotgun Between Bookshelves": "Bookshelves",
            "Pistol Before Collapse": "Before Collapse",
        }
        for hint, place in cases.items():
            with self.subTest(hint=hint):
                self.assertEqual(hints._place_from_hint(hint), place)

    def test_all_eligible_piles_have_distinct_names(self):
        piles = [e for e in data.world_locations() if e.get("kind") == "scrounge"]
        self.assertTrue(piles)
        names = []
        for entry in piles:
            with self.subTest(unique=entry["unique"]):
                self.assertIn(entry["unique"], hints.HINT_BY_UNIQUE)
                self.assertEqual(entry["name"], hints.HINT_BY_UNIQUE[entry["unique"]])
            names.append(entry["name"])
        self.assertEqual(len(names), len(set(names)))
        ids = data.location_name_to_id()
        self.assertEqual(len({loc["name"] for loc in data.LOCATIONS}), len(data.LOCATIONS))
        for index, loc in enumerate(data.LOCATIONS, start=1):
            self.assertEqual(ids[loc["name"]], data.BASE_ID + index)
        self.assertEqual(len(ids), len(set(ids.values())))

    def test_authored_labels_resolve(self):
        self.assertEqual(hints.unmatched_hints(), [])
        keys = [(mk, label) for mk, label, _ in hints.HINT_LABELS]
        self.assertEqual(len(keys), len(set(keys)))

    def test_original_pickup_and_map_are_preserved(self):
        expected = {
            "SC_GREENBELT1_DynamitePickup_01": "Greenbelt - Dynamite Bank Secret Passage Shelf Left 1",
            "SC_GREENBELT1_ShotGunPickup_03": "Greenbelt - Shotgun Bank Interior between Soda Fridges",
            "SC_ESTATES_MachinegunAmmoPickup_02": "Estates - Machine Gun Ammo Cop House Bedroom Footlocker",
            "SC_LIBRARY2_SledgePickup_01": "Burning Library - Sledgehammer Dog Pit",
            "COLA_EASTMALL_01": "East Mall - Crackola Machines on the Lower Level",
            "COLA_EASTMALL_02": "East Mall - Crackola Machines near Glock Table",
        }
        for unique, name in expected.items():
            with self.subTest(unique=unique):
                self.assertEqual(hints.HINT_BY_UNIQUE[unique], name)

    def test_hunt_day_gates(self):
        import random

        gated = data.HUNT_CLOSED_DAYS
        self.assertTrue(gated)
        for unique in gated:
            self.assertNotIn(unique, data.BLOCKED_SCROUNGE_UNIQUES)
            self.assertIn(unique, hints.HINT_BY_UNIQUE)

        def chosen(day_west, day_nap, loot=False, seed=0):
            days = {m["key"]: 0 for m in data.MAPS}
            days["WESTMALL"] = day_west
            days["GREENBELT2"] = day_nap
            rows = data.choose_scrounge(
                random.Random(seed),
                max_tokens=15,
                lootsanity=loot,
                hunt_days=days,
            )
            return {e["unique"] for e in rows}

        def expect(rows, day_west, day_nap):
            for unique, closed in gated.items():
                day = day_west if unique.startswith("SC_WESTMALL_") else day_nap
                if day in closed:
                    self.assertNotIn(unique, rows)
                else:
                    self.assertIn(unique, rows)

        expect(chosen(2, 4, loot=True), 2, 4)
        expect(chosen(3, 3, loot=True), 3, 3)
        expect(chosen(4, 3, loot=True), 4, 3)

        for seed in range(12):
            rolled = chosen(1, 4, loot=False, seed=seed)
            for unique, closed in gated.items():
                day = 1 if unique.startswith("SC_WESTMALL_") else 4
                if day in closed:
                    self.assertNotIn(unique, rolled)

    def test_machine_filler_counts_as_grey(self):
        tokens = {"SC_HOME_Medkit_01"}
        for unique in (
            "ATM_EASTMALL_2",
            "COLA_EASTMALL_02",
            "VUSE_EASTMALL_01",
            "VBUY_EASTMALL_03",
        ):
            self.assertTrue(data.is_machine_check(unique))
            self.assertTrue(data.counts_as_grey_check(unique, tokens))
        self.assertFalse(data.is_machine_check("SC_HOME_Medkit_01"))
        self.assertFalse(data.is_machine_check(""))
        self.assertTrue(data.counts_as_grey_check("SC_HOME_Medkit_01", tokens))
        self.assertFalse(data.counts_as_grey_check("SC_OTHER", tokens))
        self.assertTrue(data.counts_as_grey_check("SC_OTHER", None))
        self.assertTrue(data.counts_as_grey_check("SC_OTHER", set()))
        self.assertFalse(data.counts_as_grey_check("", tokens))

    def test_cop_uniform_gates_police_armory(self):
        self.assertTrue(data.requires_cop_uniform("Police Station - Dynamite Armory"))
        self.assertTrue(data.requires_cop_uniform("Police Station - The Last Dynamite Armory"))
        self.assertTrue(data.requires_cop_uniform("Police Station - Gas Can Armory 2"))
        self.assertFalse(data.requires_cop_uniform(
            "Police Station - Cop Uniform Locker Room Locker"))
        self.assertFalse(data.requires_cop_uniform(
            "Police Station - Cop Uniform Evidence Room Shelves"))
        self.assertFalse(data.requires_cop_uniform("Brewery - Cop Uniform Gimp Room"))
        self.assertFalse(data.requires_cop_uniform(
            "Clinic Area - Gas Can Polar Bear Patrol Armory"))
        self.assertTrue(data.requires_cop_uniform(
            "Police Station (Tuesday) - Dynamite Armory"))
        armory = [
            loc["name"] for loc in data.world_locations()
            if data.requires_cop_uniform(loc["name"])
        ]
        self.assertTrue(armory)
        days = {"POLICE": 0}
        self.assertFalse(tracker.location_in_logic(armory[0], set(), days, 0))
        self.assertTrue(
            tracker.location_in_logic(armory[0], {"Cop Uniform"}, days, 0))
        self.assertTrue(tracker.location_in_logic(
            "Police Station - Cop Uniform Locker Room Locker", set(), days, 0))
        tagged = "Police Station (Wednesday) - " + armory[0].split(" - ", 1)[1]
        self.assertFalse(tracker.location_in_logic(tagged, set(), days, 0))
        self.assertTrue(
            tracker.location_in_logic(tagged, {"Cop Uniform"}, days, 0))

    def test_errand_items_include_the_weekday(self):
        self.assertEqual(data.errand_item_name("GetMilk"), "Monday Errand - Get Milk")
        self.assertEqual(
            data.errand_item_name("VisitPriest"), "Tuesday Errand - Confess Sins")
        self.assertEqual(
            data.errand_item_name("VisitDad"), "Wednesday Errand - Piss on Dad")
        self.assertEqual(
            data.errand_item_name("GetNapalm"), "Thursday Errand - Get Napalm")
        self.assertEqual(
            data.errand_item_name("VisitClinic"), "Friday Errand - Clinic")
        self.assertEqual(
            data.errand_item_name("GetSignatures"), "Any Day Errand - Petition")
        for name in data.MONDAY_STARTER_ERRANDS:
            self.assertIn(name, data.item_name_to_id())
        self.assertEqual(
            data.errand_item_names_for_day(0)[2], "Monday Errand - Get Milk")

    def test_token_hints_include_the_hunt_day(self):
        ids = data.location_name_to_id()
        lookup = data.name_to_unique_lookup()
        axe = None
        for loc in data.LOCATIONS:
            if loc["name"] == "Greenbelt - Axe in Wooden Fence Near Water Tank":
                axe = loc
                break
        self.assertIsNotNone(axe)
        shown = data.with_hunt_day(axe["name"], 1)
        self.assertEqual(
            shown, "Greenbelt (Tuesday) - Axe in Wooden Fence Near Water Tank")
        self.assertEqual(data.strip_hunt_day(shown), axe["name"])
        self.assertEqual(data.hunt_day_index(shown), 1)
        self.assertIsNone(data.hunt_day_index(axe["name"]))
        self.assertEqual(lookup[shown], axe["unique"])
        self.assertGreater(ids[shown], data.BASE_ID + len(data.LOCATIONS))
        self.assertEqual(data.with_hunt_day(shown, 1), shown)
        token_count = 0
        for loc in data.LOCATIONS:
            if loc.get("kind") != "scrounge" or " - " not in loc["name"]:
                continue
            token_count += 1
            for day in range(5):
                variant = data.with_hunt_day(loc["name"], day)
                self.assertIn(variant, ids)
                self.assertEqual(lookup[variant], loc["unique"])
        self.assertGreater(token_count, 100)

    def test_trap_selection_keeps_old_switch(self):
        all_traps = set(data.TRAP_NAMES)
        self.assertEqual(data.coerce_trap_selection(True), all_traps)
        self.assertEqual(data.coerce_trap_selection("yes"), all_traps)
        self.assertEqual(data.coerce_trap_selection(False), set())
        self.assertEqual(data.coerce_trap_selection("off"), set())
        self.assertEqual(
            data.coerce_trap_selection(["Piss Trap", "Gimp Trap"]),
            {"Piss Trap", "Gimp Trap"},
        )
        self.assertEqual(len(all_traps), 7)

    def test_tracker_summary_counts_errands_apart_from_tokens(self):
        token = next(
            loc for loc in data.world_locations()
            if loc.get("kind") == "scrounge"
            and " - " in loc["name"]
            and not data.requires_cop_uniform(loc["name"])
        )
        map_key = data.TOKEN_UNIQUE_TO_MAP[token["unique"]]
        shown = data.with_hunt_day(token["name"], 0)
        milk = data.errand_item_name("GetMilk")
        dad = data.errand_item_name("VisitDad")
        names = [
            "Lucky Ganesh - Get Milk",
            "Office Complex - Pick Up Paycheck",
            "Cemetery - Piss on Dad",
            "Money Shot Laundromat - Pickup Laundry",
            "Home - End of the Week",
            shown,
        ]

        in_logic, _missing, errands = tracker.tracker_summary(
            self._tracker_ctx([milk], names, map_days={map_key: 0}))
        self.assertEqual(errands, 1)
        self.assertEqual(in_logic, 2)

        in_logic, _missing, errands = tracker.tracker_summary(
            self._tracker_ctx([milk, dad], names, map_days={map_key: 0}))
        self.assertEqual(errands, 3)
        self.assertEqual(in_logic, 4)

        _in_logic, _missing, errands = tracker.tracker_summary(
            self._tracker_ctx([], names, map_days={map_key: 0}))
        self.assertEqual(errands, 0)

    def _tracker_ctx(self, item_names, location_names, map_days):
        class Lookup:
            def __init__(self, table):
                self.table = table

            def lookup_in_game(self, index):
                return self.table.get(int(index), "")

        class NetItem:
            def __init__(self, item):
                self.item = item

        item_ids = data.item_name_to_id()
        loc_ids = data.location_name_to_id()
        item_table = {}
        items = []
        for name in item_names:
            item_id = item_ids[name]
            item_table[item_id] = name
            items.append(NetItem(item_id))
        loc_table = {}
        missing = []
        for name in location_names:
            loc_id = loc_ids[name]
            loc_table[loc_id] = name
            missing.append(loc_id)
        return types.SimpleNamespace(
            items_received=items,
            item_names=Lookup(item_table),
            missing_locations=missing,
            location_names=Lookup(loc_table),
            slot_data={"start_day": 0, "map_days": map_days},
        )


if __name__ == "__main__":
    unittest.main()
