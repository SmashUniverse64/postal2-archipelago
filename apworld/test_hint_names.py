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
        authored = {f"{hints.MAP_PREFIX[mk]} - {hint}" for mk, _, hint in hints.HINT_LABELS}
        names = []
        for entry in piles:
            with self.subTest(unique=entry["unique"]):
                self.assertIn(entry["unique"], hints.HINT_BY_UNIQUE)
                self.assertEqual(entry["name"], hints.HINT_BY_UNIQUE[entry["unique"]])
                self.assertIn(entry["name"], authored, "Missing an explicit landmark hint")
            names.append(entry["name"])
        self.assertEqual(len(names), len(set(names)))

    def test_legacy_ids_and_appended_piles(self):
        ids = data.location_name_to_id()
        self.assertEqual(len({loc["name"] for loc in data.LOCATIONS}), len(data.LOCATIONS))
        # Pre-1.2 bases are followed by the original five weekday IDs per pile.
        original = [loc for loc in data.LOCATIONS if loc["unique"] != "Enter_PARADE"]
        for index, loc in enumerate(original[:3142], start=1):
            self.assertEqual(ids[loc["name"]], data.BASE_ID + index)
        index = 3142
        for loc in original[:3142]:
            if loc.get("kind") == "scrounge":
                for day in range(5):
                    index += 1
                    self.assertEqual(ids[data.with_hunt_day(loc["name"], day)], data.BASE_ID + index)
        self.assertEqual(index, 18007)
        for loc in original[3142:]:
            for name in [loc["name"]] + [data.with_hunt_day(loc["name"], day) for day in range(5)]:
                index += 1
                self.assertEqual(ids[name], data.BASE_ID + index)
        self.assertEqual(ids["Enter Earl's Elephant Farm"], data.BASE_ID + index + 1)
        self.assertEqual(len(ids), len(set(ids.values())))

    def test_farm_entrance_and_hunt_days(self):
        farm = "Earl's Elephant Farm"
        for enabled in (False, True):
            rows = data.world_locations(enabled, enabled, enabled, scrounge_uniques=set())
            self.assertEqual([r["name"] for r in rows if r["unique"] == "Enter_PARADE"], ["Enter " + farm])
        piles = [r for r in data.world_locations() if r.get("map") == "PARADE"]
        self.assertEqual(len(piles), 7)
        for r in piles:
            self.assertTrue(r["name"].startswith(farm + " - "))
        days = {"PARADE": 3}
        self.assertFalse(tracker.location_in_logic("Enter " + farm, set(), days, start_day=1))
        self.assertTrue(tracker.location_in_logic("Enter " + farm, set(), days, start_day=3))

    def test_authored_labels_resolve(self):
        self.assertEqual(hints.unmatched_hints(), [])
        keys = [(mk, label) for mk, label, _ in hints.HINT_LABELS]
        self.assertEqual(len(keys), len(set(keys)))

    def test_original_pickup_and_map_are_preserved(self):
        expected = {
            "SC_GREENBELT1_DynamitePickup_01": "Greenbelt - Dynamite Bank Secret Passage Shelf Left 1",
            "SC_GREENBELT1_ShotGunPickup_03": "Greenbelt - Shotgun Bank Interior between Soda Fridges",
            "SC_BREWERY_ScythePickup_01": "Brewery - Scythe in Hallway with Pipes",
            "SC_SUBURBS-1_CatnipPickup_01": "Main Street - Catnip in Cat Sanctuary Behind Lucky Ganesh",
            "SC_SUBURBS-4_MachetePickup_01": "Suburbs East - Machete behind Meat World Counter",
            "SC_ESTATES_MachinegunAmmoPickup_02": "Estates - Machine Gun Ammo Cop House Bedroom Footlocker",
            "SC_ESTATES_FlamePickup_04": "Estates - Flamethrower by Trash Pail in Gangster House Bathroom",
            "SC_ESTATES_GunRadarPlugPickup_01": "Estates - Piranha Plug-in Condemned House Interior",
            "SC_LIBRARY2_SledgePickup_01": "Burning Library - Sledgehammer Dog Pit",
            "SC_PARADE_MP5Pickup_01": "Earl's Elephant Farm - MP5 at Corner Lamppost by Concrete Dock Wall",
            "SC_SUBURBS-2_RiflePickup_02": "Ghetto - Hunting Rifle above Grenades in Bates Hotel Room A-1 Closet",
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

        def chosen(days, loot=False, seed=0):
            rows = data.choose_scrounge(
                random.Random(seed), max_tokens=15, lootsanity=loot, hunt_days=days,
            )
            return {e["unique"] for e in rows}

        for day in range(1, 5):
            days = {"WESTMALL": day, "GREENBELT2": max(day, 3), "CHURCH": day}
            full = chosen(days, loot=True)
            for unique, closed in gated.items():
                hunt = days[data.TOKEN_UNIQUE_TO_MAP[unique]]
                self.assertEqual(unique in full, hunt not in closed, (unique, hunt))
            for seed in range(3):
                self.assertTrue(chosen(days, seed=seed) <= full)

    def test_church_shipping_container(self):
        import random

        self.assertEqual(data.map_min_day("CHURCH"), 1)
        self.assertIn(1, {data.choose_map_days(random.Random(i))["CHURCH"] for i in range(100)})
        confession = data.errand_item_name("VisitPriest")
        other = data.errand_item_name("ReturnBook")
        names = data.location_unique_to_name()
        for number in (10, 11, 12):
            unique = f"SC_CHURCH_MedKitPickup_{number}"
            self.assertEqual([d for d in range(5) if data.pile_open_on_hunt_day(unique, d)], [1])
            for name in (names[unique], data.with_hunt_day(names[unique], 1)):
                self.assertFalse(tracker.location_in_logic(name, {other}, {"CHURCH": 1}))
                self.assertFalse(tracker.location_in_logic(name, set(), {"CHURCH": 1}, start_day=1))
                self.assertTrue(tracker.location_in_logic(name, {confession}, {"CHURCH": 1}))
                self.assertFalse(tracker.location_in_logic(name, {confession}, {"CHURCH": 2}, start_day=2))
            self.assertFalse(tracker.location_in_logic(
                data.with_hunt_day(names[unique], 3), {confession}, start_day=3))

        # The axe outside the gate and the medkits behind the containers
        # need no cutscene. The cemetery stays closed until Wednesday.
        for unique in ("SC_CHURCH_AxePickup_01", "SC_CHURCH_MedKitPickup_16",
                       "SC_CHURCH_MedKitPickup_17", "Enter_CHURCH"):
            self.assertTrue(tracker.location_in_logic(names[unique], {other}, {"CHURCH": 1}))
        for unique in ("SC_CHURCH_RiflePickup_01", "SC_CHURCH_MedKitPickup_01"):
            self.assertFalse(tracker.location_in_logic(names[unique], {confession}, {"CHURCH": 1}))
            self.assertTrue(tracker.location_in_logic(names[unique], set(), {"CHURCH": 2}, start_day=2))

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

    def test_burning_library_requires_return_book(self):
        days = {"LIBRARY1": 1, "LIBRARY2": 1}
        other_tuesday = {data.errand_item_name("VisitPriest")}
        book = data.errand_item_name("ReturnBook")
        locations = data.world_locations()
        burning = [loc for loc in locations if loc.get("map") == "LIBRARY2"
                   or loc["unique"] == "Enter_LIBRARY2"]
        self.assertEqual(len(burning), 18)  # 17 loot piles and the entrance
        for loc in burning:
            names = [loc["name"]]
            if loc.get("kind") == "scrounge":
                names.append(data.with_hunt_day(loc["name"], 1))
            for name in names:
                with self.subTest(name=name):
                    self.assertFalse(tracker.location_in_logic(name, other_tuesday, days))
                    self.assertFalse(tracker.location_in_logic(name, set(), days, start_day=1))
                    self.assertTrue(tracker.location_in_logic(name, {book}, days))
        for loc in locations:
            if loc.get("map") == "LIBRARY1" or loc["unique"] == "Enter_LIBRARY1":
                self.assertTrue(tracker.location_in_logic(loc["name"], other_tuesday, days))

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
