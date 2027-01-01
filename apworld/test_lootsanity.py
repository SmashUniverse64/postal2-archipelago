"""Offline catalog and game-bridge regressions. Run with python apworld/test_lootsanity.py."""

from collections import Counter
import importlib
from pathlib import Path
import random
import re
import sys
import types
import unittest
from unittest.mock import AsyncMock, patch


PACKAGE = "_postal2_loot_tests"
ROOT = Path(__file__).resolve().parent
package = types.ModuleType(PACKAGE)
package.__path__ = [str(ROOT / "postal2")]
sys.modules[PACKAGE] = package
data = importlib.import_module(f"{PACKAGE}.data")

# Use the real client protocol methods without importing the AP GUI or opening sockets.
with patch.dict(sys.modules, {
    "NetUtils": types.SimpleNamespace(ClientStatus=object, NetworkItem=object),
    "Utils": types.SimpleNamespace(async_start=None, persistent_load=None, persistent_store=None),
    "CommonClient": types.SimpleNamespace(CommonContext=object, ClientCommandProcessor=object),
}):
    client = importlib.import_module(f"{PACKAGE}.Client")
    Context = client._build_context_class()


class LootsanityTests(unittest.TestCase):
    def test_hunt_days_and_caps(self):
        for seed in range(10):
            rng = random.Random(seed)
            days = data.choose_map_days(rng, seed % 5)
            full = data.choose_scrounge(rng, hunt_days=days, max_tokens=6, lootsanity=True)
            keys = {p["unique"] for p in full}
            expected = {p["unique"] for p in data.world_locations()
                        if p.get("kind") == "scrounge"
                        and data.pile_open_on_hunt_day(p["unique"], days[p["map"]])}
            self.assertEqual(expected, keys)
            self.assertEqual(len(keys), len(full))
            counts = Counter(p["map"] for p in full)
            self.assertEqual(len(counts), 27)
            self.assertEqual(counts["PARADE"], 7)
            self.assertGreaterEqual(days["PARADE"], 1)
            self.assertEqual(counts["GREENBELT1"], 319)
            self.assertIn("SC_RWSBLOCK_RadarPickup_03", keys)
            self.assertIn("SC_POLICE_CatnipPickup_02", keys)
            normal = data.choose_scrounge(rng, hunt_days=days, max_tokens=6)
            self.assertTrue(all(p["unique"] in keys for p in normal))
            self.assertLessEqual(max(Counter(p["map"] for p in normal).values()), 6)

    def test_preview_model_allowlist_tracks_inventory_grants(self):
        source = (ROOT.parent / "Classes" / "APTokenPreview.uc").read_text(encoding="utf-8")
        cases = re.findall(r"""case "([^"]+)": return class'([^']+)'""", source)
        grants = {v.split(":")[0] for v in client.ITEM_GRANT.values() if "." in v.split(":")[0]}
        expected = [(grant.upper(), grant) for grant in grants]
        expected.append(("OWNEDAMMO", "Inventory.MachinegunAmmoPickup"))
        self.assertCountEqual([c for c in cases if not c[0].startswith("ERRAND:")], expected)

    def test_errand_and_warp_preview_models(self):
        source = (ROOT.parent / "Classes" / "APTokenPreview.uc").read_text(encoding="utf-8")
        cases = re.findall(r"""case "(ERRAND:[^"]+|WARP)": (?:return class|Item.Model = StaticMesh)'([^']+)'""", source)
        errands = [f"ERRAND:{e['unique'].upper()}" for e in data.ERRAND_UNLOCKS]
        self.assertCountEqual([key for key, model in cases], errands + ["WARP"])
        self.assertEqual(len({model for key, model in cases}), len(cases))
        self.assertNotIn("ERRAND:PICKUPLAUNDRY", errands)
        models = dict(cases)
        self.assertEqual(models["WARP"], "Archipelago.APWarpPin")
        self.assertEqual(models["ERRAND:GETPAYCHECK"], "Inventory.PaycheckPickup")
        self.assertEqual(models["ERRAND:CASHPAYCHECK"], "Timb_mesh.bank.money_bag")
        self.assertEqual(models["ERRAND:VISITDAD"], "Zo_Highland_Meshes.Cemetary.zo_dad_headstone")

    def test_recorded_check_capacity(self):
        # Include all other checks and even mutually exclusive hunt-day piles.
        src = (ROOT.parent / "Classes" / "APGameInfo.uc").read_text(encoding="utf-8")
        state = (ROOT.parent / "Classes" / "APGameState.uc").read_text(encoding="utf-8")
        parts = int(re.search(r"const RecBlobPartCap = (\d+)", src)[1])
        limit = int(re.search(r"const RecBlobLenCap = (\d+)", src)[1])
        self.assertIn(f"RecBlobs[{parts}]", state)
        keys = [p["unique"] for p in data.world_locations()] + [e["unique"] for e in client.weekend.LOCATIONS]
        self.assertLess(len(keys), client.MAX_QUEUED_CHECKS)
        for seed in range(5):
            random.Random(seed).shuffle(keys)
            used = length = 1
            for key in keys:
                self.assertTrue(client.is_valid_check_unique(key))
                if length + len(key) + 1 >= limit:
                    used += 1
                    length = 1
                length += len(key) + 1
            self.assertLessEqual(used, parts)


class WeekendTests(unittest.TestCase):
    def test_catalog_and_mission_ids(self):
        aw = client.weekend
        self.assertEqual(len(aw.MAP_CHAPTER), 21)
        self.assertEqual(len(aw.MISSIONS), 13)
        self.assertEqual(len(aw.BY_NAME), len(aw.LOCATIONS))
        self.assertEqual(len({p["id"] for p in aw.LOCATIONS}), len(aw.LOCATIONS))
        weekday = {i for n, i in client.NAME_TO_ID.items() if n not in aw.BY_NAME}
        for e in aw.LOCATIONS:
            self.assertNotIn(e["id"], weekday)
            self.assertEqual(client.NAME_TO_ID[e["name"]], e["id"])
            self.assertEqual(client.UNIQUE_TO_NAME[e["unique"]], e["name"])
            self.assertEqual(client.UNIQUE_UPPER_TO_NAME[e["unique"].upper()], e["name"])

    def test_weekend_fixed_spots_are_available(self):
        # Both the live pickup and the fallback spawn use this ID. Preserve
        # the source coordinates for matching against the exported map.
        game = (ROOT.parent / "Classes/APGameInfo.uc").read_text(encoding="latin1")
        fixed = re.findall(r'if \(U ~= "(SC_AW_[^"]+)"\)\s+Spot = vect\(', game)
        self.assertEqual(len(set(fixed)), len(fixed))
        enabled = {p["unique"] for p in client.weekend.choose_loot(random.Random(0), 6, True)}
        self.assertGreaterEqual(len(fixed), 6)
        self.assertFalse(set(fixed) - enabled)

    def test_chapter_gates_and_pool(self):
        aw = client.weekend
        tracker = importlib.import_module(f"{PACKAGE}.tracker")
        blocked = importlib.import_module(f"{PACKAGE}.aw_review").BLOCKED
        available = aw.choose_loot(random.Random(0), 6, True)
        self.assertEqual({e["unique"] for e in available}, {e["unique"] for e in aw.PILES} - blocked)
        self.assertEqual({e["map"] for e in available}, set(aw.MAP_CHAPTER))
        for e in aw.LOCATIONS:
            unlock = aw.UNLOCKS[e["chapter"]]
            self.assertFalse(tracker.location_in_logic(e["name"], set(aw.UNLOCKS) - {unlock}))
            self.assertTrue(tracker.location_in_logic(e["name"], {unlock}))
        for seed in range(4):
            chosen = aw.choose_loot(random.Random(seed), 6, False)
            self.assertLessEqual(max(Counter(e["map"] for e in chosen).values()), 6)
            self.assertFalse(blocked.intersection(e["unique"] for e in chosen))


class ClipboardTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.saved = {}
        self.enterContext(patch.object(client, "persistent_load", return_value=self.saved))
        self.store = self.enterContext(patch.object(
            client, "persistent_store",
            side_effect=lambda category, key, value: self.saved.setdefault(category, {}).update({key: value}),
        ))

    def context(self, seed="week", team=0, slot=1):
        ctx = Context.__new__(Context)
        ctx.ap_seed, ctx.team, ctx.slot = seed, team, slot
        ctx.auth, ctx.player_names = "Dude", {}
        ctx.slot_data = dict(death_link=True, token_glow=False, token_heartbeat=True)
        ctx._ap_ready = True
        ctx._server_socket_up = lambda: True
        ctx.tags = {"AP", "DeathLink"}
        ctx.send_game = AsyncMock()
        ctx.send_death = AsyncMock()

        def subscribe(enabled):
            if enabled:
                ctx.tags.add("DeathLink")
            else:
                ctx.tags.discard("DeathLink")

        ctx.update_death_link = AsyncMock(side_effect=subscribe)
        ctx._load_clipboard()
        return ctx

    async def test_overrides_survive_sync_and_are_private_to_seed_team_slot(self):
        ctx = self.context()
        await ctx._send_options()
        for line in ("OPTION DEATHLINK 1", "OPTION GLOW 0", "OPTION BEEP 1", "CLIPBOARD 1"):
            ctx.send_game.assert_any_await(line)
        for option in ("DEATHLINK 0", "GLOW 1", "BEEP 0"):
            await ctx.handle_game_line("SETOPTION " + option)
            ctx.send_game.assert_awaited_with("OPTION " + option)
        ctx.send_game.reset_mock()
        for connected in (ctx, self.context()):
            await connected._send_options()
            for line in ("OPTION DEATHLINK 0", "OPTION GLOW 1", "OPTION BEEP 0"):
                connected.send_game.assert_any_await(line)
        self.assertTrue(ctx.slot_data["death_link"])
        for other in (self.context(seed="new"), self.context(team=1), self.context(slot=2)):
            self.assertEqual(other._clipboard_overrides, {})

    async def test_reconnect_subscribes_using_the_saved_choice(self):
        await self.context().handle_game_line("SETOPTION DEATHLINK 0")
        ctx = self.context()
        ctx._seed_changed = False
        ctx._check_queue, ctx.locations_checked = [], set()
        ctx._push_world_state = AsyncMock()
        ctx._push_tracker = AsyncMock()
        ctx._push_vendor_hints = AsyncMock()
        ctx.game_writer = None
        await ctx._on_connected()
        ctx.update_death_link.assert_awaited_once_with(False)
        ctx.send_game.assert_any_await("OPTION DEATHLINK 0")

    async def test_death_link_subscription_and_both_directions(self):
        ctx = self.context()
        await ctx.handle_game_line("SETOPTION BEEP 0")
        await ctx.handle_game_line("SETOPTION GLOW 1")
        ctx.update_death_link.assert_not_awaited()
        await ctx.handle_game_line("SETOPTION DEATHLINK 0")
        ctx.update_death_link.assert_awaited_once_with(False)
        ctx.send_game.reset_mock()
        await ctx.handle_game_line("DIED")
        ctx.on_deathlink({"cause": "late event"})
        ctx.send_death.assert_not_awaited()
        ctx.send_game.assert_not_awaited()
        await ctx.handle_game_line("SETOPTION DEATHLINK 1")
        ctx.update_death_link.assert_awaited_with(True)
        await ctx.handle_game_line("DIED")
        ctx.send_death.assert_awaited_once()

    async def test_invalid_and_disconnected_changes_do_not_persist(self):
        ctx = self.context()
        for arg in ("GLOW 2", "LOOTSANITY 1", "STARTDAY 1", "BEEP", "DEATHLINK 0 extra"):
            await ctx.handle_game_line("SETOPTION " + arg)
        ctx.send_game.assert_not_awaited()
        ctx._server_socket_up = lambda: False
        await ctx.handle_game_line("SETOPTION DEATHLINK 0")
        ctx.send_game.assert_any_await("OPTION DEATHLINK 1")
        ctx.send_game.assert_any_await("CLIPBOARD 0")
        ctx.update_death_link.assert_not_awaited()
        self.store.assert_not_called()


class PetitionTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        ctx = self.ctx = Context.__new__(Context)
        ctx.slot = 1
        ctx._ap_ready = True
        ctx._petition_reward = None
        ctx.missing_locations = {client.PETITION_ID}
        ctx.checked_locations = set()
        ctx.slot_info = {1: types.SimpleNamespace(name="Yaeger", game="Postal 2"),
                         2: {"name": "Player Two", "game": "Other Game"}}
        ctx.player_names = {1: "Dude", 2: "An alias"}
        names = {(1, 123): "Shotgun", (2, 123): "Progressive Hookshot"}
        ctx.item_names = types.SimpleNamespace(lookup_in_slot=lambda item, slot: names[slot, item])
        ctx.send_msgs = AsyncMock()
        ctx.send_game = AsyncMock()
        ctx._send_scrounge = AsyncMock()
        ctx._send_checked = AsyncMock()

    async def test_private_scout_and_replay_on_travel(self):
        ctx = self.ctx
        await ctx._push_world_state()
        ctx.send_msgs.assert_awaited_once_with([{"cmd": "LocationScouts", "locations": [client.PETITION_ID],
                                                "create_as_hint": 0}])
        await ctx._on_location_info({"locations": [dict(location=client.PETITION_ID, item=123, player=2)]})
        ctx.send_game.assert_called_with("PETITION Grant Player Two their Progressive Hookshot")
        ctx.send_game.reset_mock()
        await ctx._push_world_state()
        ctx.send_game.assert_any_await("PETITION Grant Player Two their Progressive Hookshot")
        self.assertEqual(ctx.send_msgs.await_count, 1)
        self.assertEqual(ctx.missing_locations, {client.PETITION_ID})

    async def test_own_item_and_checked_location(self):
        ctx = self.ctx
        ctx.checked_locations, ctx.missing_locations = ctx.missing_locations, set()
        await ctx._push_petition()
        ctx.send_msgs.assert_awaited_once()
        await ctx._on_location_info({"locations": [
            types.SimpleNamespace(location=client.PETITION_ID, item=123, player=1)]})
        ctx.send_game.assert_called_with("PETITION Grant Yaeger their Shotgun")

    async def test_unknown_remote_item_keeps_vanilla_paper(self):
        await self.ctx._on_location_info({"locations": [dict(location=client.PETITION_ID, item=456, player=2)]})
        self.ctx.send_game.assert_awaited_once_with("PETITION")

    async def test_printable_bounded_line(self):
        ctx = self.ctx
        ctx.slot_info = {}
        ctx.player_names = {2: "Am\u00e9lie\r\nTwo"}
        ctx.item_names = types.SimpleNamespace(lookup_in_slot=lambda *_: "$5\0\t" + "W"*200)
        await ctx._on_location_info({"locations": [dict(location=client.PETITION_ID, item=123, player=2)]})
        line, = ctx.send_game.await_args.args
        self.assertTrue(line.startswith("PETITION Grant Amelie Two their $5 W"))
        self.assertTrue(line.isascii() and line.isprintable() and line.endswith("..."))
        self.assertEqual(len(line.removeprefix("PETITION ")), 160)


class ErrandSyncTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.saved = {}

        def save(section, key, value):
            self.saved.setdefault(section, {})[key] = value

        self.enterContext(patch.object(client, "persistent_load", return_value=self.saved))
        self.enterContext(patch.object(client, "persistent_store", side_effect=save))
        self.ids = {u: client.NAME_TO_ID[name] for u, name in client.UNIQUE_TO_NAME.items()}

    def context(self, seed="release", team=0, slot=1):
        ctx = Context.__new__(Context)
        ctx.ap_seed, ctx.team, ctx.slot = seed, team, slot
        ctx.game_writer = object()
        ctx._ap_ready = True
        ctx._server_socket_up = lambda: True
        ctx.slot_data = {}
        ctx.locations_checked, ctx.checked_locations = set(), set()
        ctx.missing_locations = set(client.ERRAND_IDS)
        ctx._pushed_checked = set()
        ctx._tracker_in_logic = -1
        ctx._check_queue = []
        ctx.send_game = AsyncMock()
        ctx.check_locations = AsyncMock()
        ctx.send_msgs = AsyncMock()
        names = {v: k for k, v in client.NAME_TO_ID.items()}
        ctx.location_names = types.SimpleNamespace(lookup_in_game=names.__getitem__)
        ctx._load_errands()
        return ctx

    async def test_farm_entry_and_legacy_hints(self):
        ctx = self.context()
        ctx._push_tracker = AsyncMock()
        await ctx.handle_game_line("CHECK Enter_PARADE")
        ctx.check_locations.assert_not_awaited()
        farm = self.ids["Enter_PARADE"]
        ctx.missing_locations.add(farm)
        await ctx.handle_game_line("CHECK ENTER_PARADE")
        ctx.check_locations.assert_awaited_once_with({farm})
        ctx.checked_locations.add(farm)
        await ctx.handle_game_line("CHECK Enter_PARADE")
        ctx.check_locations.assert_awaited_once()
        for name, unique in client.NAME_TO_UNIQUE.items():
            if name.startswith("Parade "):
                self.assertEqual(client.NAME_TO_UNIQUE[name.replace("Parade", "Earl's Elephant Farm")], unique)
        self.assertEqual(sum(n.startswith("Parade ") for n in client.NAME_TO_UNIQUE), 42)

    async def test_batch_release_and_remote_collection(self):
        ctx = self.context()
        chores = ["GetGary", "GetTree", "GetSteaks", "GetAlternator", "GivePresent"]
        names = [data.errand_item_name(u) for u in chores]
        ctx.item_names = types.SimpleNamespace(lookup_in_game=names.__getitem__)
        ctx.items_received = [types.SimpleNamespace(item=i) for i in range(5)]
        await ctx._grant_from(0, resync=False)
        self.assertEqual([call.args[0] for call in ctx.send_game.await_args_list],
                         ["UNLOCK ERRAND:" + u for u in chores])
        ctx.send_game.reset_mock()
        ctx.checked_locations = {self.ids[u] for u in chores[:-1]}
        ctx.missing_locations -= ctx.checked_locations
        ctx.checked_locations.add(self.ids["Enter_POLICE"])
        await ctx._on_remote_checks()
        self.assertEqual(client.tracker_summary(ctx), (5, 19, 5))
        ctx.send_game.assert_any_await("CHECKED Enter_POLICE", quiet=True)
        self.assertFalse(ctx._completed_errands)
        await ctx._send_checked()
        for call in ctx.send_game.await_args_list:
            self.assertFalse(any(u in call.args[0] for u in chores))
        await ctx.handle_game_line("CHECK GETGARY")
        self.assertEqual(client.tracker_summary(ctx), (4, 18, 4))
        ctx.check_locations.assert_not_awaited()
        ctx.send_msgs.assert_not_awaited()
        ctx.send_game.reset_mock()
        await ctx._send_checked()
        ctx.send_game.assert_any_await("ERRANDDONE GetGary", quiet=True)

    async def test_game_history_is_scoped_and_survives_reconnect(self):
        ctx = self.context()
        await ctx.handle_game_line("CHECK CashPaycheck")
        ctx.check_locations.assert_awaited_once_with({self.ids["CashPaycheck"]})
        for other in (self.context(seed="other"), self.context(team=1), self.context(slot=2)):
            self.assertFalse(other._completed_errands)
        restored = self.context()
        restored.checked_locations = set(client.ERRAND_IDS)
        await restored._send_checked()
        restored.send_game.assert_awaited_once_with("ERRANDDONE CashPaycheck", quiet=True)
        self.assertEqual(len(restored.pending_collected_errands()), 18)


class BridgeTests(unittest.IsolatedAsyncioTestCase):
    async def test_radar_and_armor_are_consumable_filler(self):
        ctx = Context.__new__(Context)
        ctx.send_game = AsyncMock()
        items = {item["name"]: item for item in data.ITEMS}
        weights = dict(data.FILLER_WEIGHTS)
        self.assertEqual(items["SiC Armor"]["count"], 0)
        self.assertNotIn("SiC Armor", weights)
        self.assertGreater(weights["Kevlar"], weights["Body Armor"])
        self.assertGreater(items["Kevlar"]["count"], items["Body Armor"]["count"])
        for name, cls, amount in (("Bass Sniffer", "RadarInv", 60),
                                  ("Kevlar", "KevlarInv", 0),
                                  ("Body Armor", "BodyArmorInv", 0)):
            self.assertEqual(items[name]["classification"], "filler")
            self.assertGreater(weights[name], 0)
            ctx.item_names = types.SimpleNamespace(lookup_in_game=lambda i: name)
            for resync in (False, True):
                ctx.send_game.reset_mock()
                await ctx.grant_item(types.SimpleNamespace(item=1, flags=0), 7, resync=resync)
                ctx.send_game.assert_awaited_once_with(f"FILLER Inventory.{cls} {amount} 7")

    async def test_preview_scout_and_multiworld_filter(self):
        ctx = Context.__new__(Context)
        ctx.slot = 1
        ctx.slot_info = {2: types.SimpleNamespace(game="Postal 2"), 3: {"game": "Other Game"}}
        ctx._ap_ready = True
        ctx._preview_cache = {}
        ctx._preview_map = ""
        keys = [u for u in client.TOKEN_UNIQUE_TO_MAP if u.startswith("SC_GREENBELT1_")][:12]
        ids = [client.NAME_TO_ID[data.with_hunt_day(client.UNIQUE_TO_NAME[u], 1)] for u in keys]
        other = next(u for u in client.TOKEN_UNIQUE_TO_MAP if u.startswith("SC_RWSBLOCK_"))
        other_id = client.NAME_TO_ID[client.UNIQUE_TO_NAME[other]]
        ctx.missing_locations = set(ids + [other_id])
        names = {v: k for k, v in client.NAME_TO_ID.items()}
        ctx.location_names = types.SimpleNamespace(lookup_in_game=names.__getitem__)
        items = {1: "Pistol", 2: "$20", 3: "Tuesday Errand - Return Book",
                 4: next(k for k, v in client.ITEM_GRANT.items() if v.startswith("TRAP:")),
                 5: "Spare Ammo", 6: "Warp Point - East Suburbs"}
        ctx.item_names = types.SimpleNamespace(lookup_in_slot=lambda i, player: items[i])
        messages, lines = [], []

        async def capture_messages(msgs):
            messages.extend(msgs)

        async def capture_line(line):
            lines.append(line)

        ctx.send_msgs = capture_messages
        ctx.send_game = capture_line
        await ctx.handle_game_line("PREVIEWMAP Greenbelt1")
        self.assertEqual(messages, [{"cmd": "LocationScouts", "locations": sorted(ids), "create_as_hint": 0}])
        await ctx._on_location_info({"locations": [
            dict(location=ids[0], player=1, item=2),
            types.SimpleNamespace(location=ids[1], player=2, item=1),
            dict(location=ids[2], player=3, item=1),  # Same name and ID in a different game.
            dict(location=ids[3], player=99, item=1),
            dict(location=ids[4], player=1, item=3),
            dict(location=ids[5], player=2, item=4),
            dict(location=ids[6], player=1, item=5),
            dict(location=ids[7], player=2, item=5),
            dict(location=ids[8], player=3, item=5),
            dict(location=ids[9], player=2, item=6),
            dict(location=ids[10], player=3, item=6),
            dict(location=ids[11], player=3, item=3),
            dict(location=other_id, player=2, item=1),  # Late response for another map.
        ]})
        expected = [f"PREVIEW {keys[0]} Inventory.MoneyInv", f"PREVIEW {keys[1]} Inventory.PistolWeapon",
                    f"PREVIEW {keys[2]} APTOKEN",
                    f"PREVIEW {keys[4]} ERRAND:ReturnBook", f"PREVIEW {keys[5]} TRAP",
                    f"PREVIEW {keys[6]} OWNEDAMMO",
                    f"PREVIEW {keys[7]} OWNEDAMMO", f"PREVIEW {keys[8]} APTOKEN",
                    f"PREVIEW {keys[9]} WARP", f"PREVIEW {keys[10]} APTOKEN",
                    f"PREVIEW {keys[11]} APTOKEN"]
        self.assertEqual(lines, expected)
        lines.clear()
        ctx.missing_locations.remove(ids[0])
        await ctx.handle_game_line("PREVIEWMAP GREENBELT1")
        self.assertEqual(lines, expected[1:])
        self.assertEqual(len(messages), 1)

    def test_foreign_preview_uses_slot_game_without_item_lookup(self):
        ctx = Context.__new__(Context)
        ctx.slot = 1
        ctx.slot_info = {2: types.SimpleNamespace(game="Another Game"), 3: {"game": ""}}
        ctx.item_names = types.SimpleNamespace(lookup_in_slot=lambda *_: self.fail("foreign item lookup"))
        self.assertEqual(ctx._preview_grant(2, 999999), "APTOKEN")
        for slot in (0, 3, 99):
            self.assertEqual(ctx._preview_grant(slot, 999999), "")

    async def test_trap_disguise_preserves_delivery(self):
        ctx = Context.__new__(Context)
        ctx.slot = 1
        ctx.slot_info = {2: {"game": "Other Game"}}
        traps = {name: grant for name, grant in client.ITEM_GRANT.items() if grant.startswith("TRAP:")}
        self.assertTrue(traps)
        names = list(traps)
        ctx.item_names = types.SimpleNamespace(lookup_in_game=names.__getitem__,
                                              lookup_in_slot=lambda i, player: names[i])
        for i, name in enumerate(names):
            with self.subTest(name=name):
                ctx.send_game = AsyncMock()
                self.assertEqual(ctx._preview_grant(1, i), "TRAP")
                self.assertEqual(ctx._preview_grant(2, i), "APTOKEN")
                ctx.send_game.assert_not_awaited()
                item = types.SimpleNamespace(item=i, flags=0b100)
                await ctx.grant_item(item, i)
                self.assertEqual([call.args[0] for call in ctx.send_game.await_args_list],
                                 [f"MSG Trap: {name}", f"TRAP {traps[name].split(':')[1]} {i}"])
                ctx.send_game.reset_mock()
                await ctx.grant_item(item, i, resync=True)
                ctx.send_game.assert_not_awaited()

    async def test_vendor_preview_preserves_hints_and_abstract_items_keep_logo(self):
        ctx = Context.__new__(Context)
        ctx.slot = 1
        ctx.slot_info = {2: {"game": "Postal 2"}}
        ctx._preview_cache = {}
        ctx._preview_map = "GREENBELT1"
        ctx._vendor_hints = {}
        ctx._extra_grey = set()
        ctx.ap_seed = "test"
        key = "VBUY_GREENBELT1_01"
        name = client.UNIQUE_TO_NAME[key]
        loc_id = client.NAME_TO_ID[name]
        ctx.location_names = types.SimpleNamespace(lookup_in_game=lambda _: name)
        names = list(client.ITEM_GRANT)
        ctx.item_names = types.SimpleNamespace(lookup_in_slot=lambda i, player: names[i])
        for i, item in enumerate(names):
            if client.ITEM_GRANT[item].startswith("ERRAND:"):
                self.assertEqual(ctx._preview_grant(2, i), client.ITEM_GRANT[item])
            elif client.ITEM_GRANT[item].startswith("WARP:"):
                self.assertEqual(ctx._preview_grant(2, i), "WARP")
            elif client.ITEM_GRANT[item].startswith("TRAP:"):
                self.assertEqual(ctx._preview_grant(2, i), "TRAP")
            elif item == "Spare Ammo":
                self.assertEqual(ctx._preview_grant(2, i), "OWNEDAMMO")
                self.assertEqual(client.ITEM_GRANT[item], "OWNEDAMMO:40")
            elif "." not in client.ITEM_GRANT[item].split(":")[0]:
                self.assertEqual(ctx._preview_grant(2, i), "", item)
        lines = []

        async def capture(line):
            lines.append(line)

        ctx.send_game = capture
        await ctx._on_location_info({"locations": [
            dict(location=loc_id, item=names.index("$5"), player=2, flags=0),
        ]})
        self.assertIn(f"PREVIEW {key} Inventory.MoneyInv", lines)
        self.assertIn(f"GREY {key}", lines)
        self.assertEqual(ctx._vendor_hints[key][2], "$5")

    async def test_full_catalog_sync_and_uppercase_save_replay(self):
        rng = random.Random(1200)
        days = data.choose_map_days(rng)
        piles = data.choose_scrounge(rng, hunt_days=days, lootsanity=True)
        piles.extend(client.weekend.choose_loot(rng, 6, True))
        days.update({p["map"]: p["day"] for p in client.weekend.PILES})
        keys = [p["unique"] for p in piles]
        ctx = Context.__new__(Context)
        ctx.slot_data = dict(map_days=days, scrounge=keys, filler_tokens=keys, lootsanity=True)
        ctx._extra_grey = set()
        ctx._pushed_checked = set()
        ctx._clipboard_overrides = {}
        ctx.game_writer = object()
        ctx.slot = None
        ctx.auth = None
        ctx.locations_checked = set()
        ctx.missing_locations = set()
        lookup = {client.NAME_TO_ID[p["name"] if "chapter" in p else data.with_hunt_day(client.UNIQUE_TO_NAME[p["unique"]],
                                                       days[p["map"]])]: p["unique"] for p in piles}
        ctx.checked_locations = set(lookup)
        names = {v: k for k, v in client.NAME_TO_ID.items()}
        ctx.location_names = types.SimpleNamespace(lookup_in_game=names.__getitem__)
        lines = []

        async def capture(line, quiet=True):
            lines.append(line)

        ctx.send_game = capture
        await ctx._send_options()
        await ctx._push_world_state()
        self.assertIn("OPTION LOOTSANITY 1", lines)
        self.assertEqual(lines[-2:], ["GREYEND", "CHECKEDEND"])
        self.assertEqual([s.split()[1] for s in lines if s.startswith("SCROUNGE ")], keys)
        self.assertEqual([s[5:] for s in lines if s.startswith("GREY ")], keys)
        chunks = [s for s in lines if s.startswith("CHECKED ")]
        self.assertLessEqual(max(map(len, chunks)), client.CHECKED_LINE_CAP)
        self.assertCountEqual([u for s in chunks for u in s[8:].split("|")], keys)
        self.assertEqual(len(lookup), len(keys))
        for loc_id, unique in lookup.items():
            name = client.UNIQUE_UPPER_TO_NAME[unique.upper()]
            self.assertEqual(ctx._location_id_for_check(unique.upper(), name), loc_id)
            await ctx.on_check(unique.upper())
        self.assertFalse(ctx.locations_checked)
        ctx.slot_data = {}
        lines.clear()
        await ctx._send_options()
        self.assertIn("OPTION LOOTSANITY 0", lines)


if __name__ == "__main__":
    unittest.main()
