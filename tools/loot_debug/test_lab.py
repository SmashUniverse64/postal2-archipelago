"""Offline test suite. No installed game, AP client or external dependencies required."""
import csv
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import build
import loot_lab as lab


class ScheduleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.maps = build.catalog()

    def test_every_location_has_a_playable_probe(self):
        data = build.scan_pickups.load_data()
        expected = {row["unique"] for row in data.world_locations() if row.get("kind") == "scrounge"}
        actual = [e["key"] for m in self.maps.values() for e in m["rows"]]
        self.assertCountEqual(actual, expected)
        tasks = list(lab.plan(self.maps))
        covered = {e["key"] for k,d in tasks for e in self.maps[k]["rows"] if d in e["days"]}
        self.assertEqual(expected, covered)
        self.assertEqual(build.code(self.maps).count("AddPile("), len(expected))

    def test_exclusive_days(self):
        self.assertEqual(list(lab.plan(self.maps,"WESTMALL")), [("WESTMALL",3),("WESTMALL",4)])
        self.assertCountEqual(lab.plan(self.maps,"CHURCH"), [("CHURCH",1),("CHURCH",2)])
        church = {e["key"]:e["days"] for e in self.maps["CHURCH"]["rows"]}
        for index in (10,11,12):
            self.assertEqual(church[f"SC_CHURCH_MedKitPickup_{index}"], [1])
        self.assertEqual(church["SC_CHURCH_MedKitPickup_16"], [1,2,3,4])
        self.assertEqual(church["SC_CHURCH_RiflePickup_01"], [2,3,4])
        mall = {e["key"]:e["days"] for e in self.maps["WESTMALL"]["rows"]}
        self.assertEqual(mall["SC_WESTMALL_AxePickup_01"], [3])
        self.assertEqual(mall["SC_WESTMALL_ShearsPickup_01"], [4])
        self.assertEqual(list(lab.plan(self.maps,"BREWERY",all_days=True)), [("BREWERY",2)])
        with self.assertRaises(ValueError):
            list(lab.plan(self.maps,"BREWERY",day=0))

    def test_every_day_obeys_generator(self):
        data = build.scan_pickups.load_data()
        for key,day in lab.plan(self.maps,all_days=True):
            self.assertGreaterEqual(day,data.map_min_day(key))
            for row in self.maps[key]["rows"]:
                self.assertEqual(day in row["days"],data.pile_open_on_hunt_day(row["key"],day))


class ReportTests(unittest.TestCase):
    area = dict(name="Test map", rows=[
        dict(key="SC_A",hint="On a shelf",days=[1],xyz=[4,5,6]),
        dict(key="SC_B",hint="In a drawer",days=[2],xyz=[3,2,1])])
    log = ("ScriptLog: LOOT|BEGIN|TEST|1|1\n"
           "ScriptLog: LOOT|CHECK|SC_A\n"
           "ScriptLog: LOOT|RESULT|SC_A|PASS|Recorded|path|1,2,3|4,5,6\n"
           "ScriptLog: LOOT|END|TEST|1|1\n")

    def rows(self, log):
        return list(lab.report(log,"TEST",self.area,1))

    def test_day_and_coordinates(self):
        active, closed = self.rows(self.log)
        self.assertEqual(active[:4], ["PASS","Test map","Tuesday","On a shelf"])
        self.assertEqual(active[6:10], ["yes","SC_A","4,5,6","1,2,3"])
        self.assertEqual(closed[0],"EXCLUDED")

    def test_no_false_passes(self):
        for broken in ("",self.log.replace("TEST|1|1","TEST|0|1"),
                       self.log.split("LOOT|END")[0],self.log+"LOOT|ABORT|timeout",
                       self.log+self.log.splitlines()[2],self.log.replace("SC_A","UNKNOWN")):
            self.assertEqual(self.rows(broken)[0][0],"INCOMPLETE")
        for receipt in ("MISSING","CHECK|SC_A\nLOOT|CHECK"):
            bad = self.log.replace("CHECK",receipt)
            self.assertEqual(self.rows(bad)[0][0],"FAILED")
        self.assertEqual(self.rows(self.log.replace("path","unverified"))[0][0],"REVIEW")

    def test_review_prioritizes_uncollected_and_reopens_on_correct_day(self):
        rows = self.rows(self.log.replace("path","unverified"))
        extra = rows[0].copy()
        extra[6],extra[7],extra[2] = "no","SC_B","Wednesday"
        with TemporaryDirectory() as folder:
            path = Path(folder)/"scan-1"
            path.mkdir()
            lab.save_review(path,rows+[extra])
            with (path/"uncollected.csv").open(encoding="utf-8-sig",newline="") as f:
                self.assertEqual([r["Key"] for r in csv.DictReader(f)],["SC_B"])
            with patch("builtins.input",side_effect=["","1"]):
                self.assertEqual(lab.review(path.parent,{"TEST":self.area}),("TEST",2,"SC_B"))

    def test_review_searches_current_hint_and_preserves_old_report(self):
        rows = self.rows(self.log.replace("path","unverified"))
        rows[0][3] = "Old label"
        with TemporaryDirectory() as folder:
            path = Path(folder)/"scan-1"
            path.mkdir()
            lab.save_review(path, rows)
            original = (path/"review.csv").read_bytes()
            with patch("builtins.input",side_effect=["on a shelf","1"]):
                self.assertEqual(lab.review(path.parent,{"TEST":self.area}),("TEST",1,"SC_A"))
            self.assertEqual((path/"review.csv").read_bytes(), original)

    def test_flag_survives_rebuild_without_duplicate(self):
        log = self.log + "LOOT|FLAG|SC_A|1,2,3|1\n"*2
        with TemporaryDirectory() as folder, patch.object(lab,"run",return_value=log):
            lab.manual(None,{"TEST":self.area},"TEST",1,"",Path(folder))
            with (Path(folder)/"flags.csv").open(encoding="utf-8-sig",newline="") as f:
                flag, = csv.DictReader(f)
                self.assertEqual((flag["Day"],flag["Key"],flag["Token XYZ"]),("Tuesday","SC_A","1,2,3"))

    def test_shared_locations_keep_both_days(self):
        first,closed = self.rows(self.log)
        second = first.copy()
        second[0],second[2],second[6] = "REVIEW","Thursday","no"
        with TemporaryDirectory() as folder:
            lab.save_review(Path(folder),[first,closed,second])
            with (Path(folder)/"locations.csv").open(encoding="utf-8-sig",newline="") as f:
                shared, = csv.DictReader(f)
                self.assertEqual(shared["Tested days"],"Tuesday, Thursday")
                self.assertEqual(shared["Collected days"],"Tuesday")
                self.assertEqual(shared["Review or failed days"],"Thursday")


class SandboxTests(unittest.TestCase):
    def test_installed_files_are_untouched(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            system = root/"editor/System"
            system.mkdir(parents=True)
            cfg = b"[Editor.EditorEngine]\r\nAPPassword=example\r\nSavePath=C:\\Saves\r\n"
            for name in ("Default.ini","Postal2.ini"):
                (system/name).write_bytes(cfg)
            (system/"User.ini").write_text("[Engine.Input]\nF6=\nF7=\nF8=QuickLoad\n")
            (system/"Archipelago.u").write_bytes(b"release")
            (root/"LootLab.u").write_bytes(b"debug")
            copied = lab.prepare(root/"private",system.parent,root/"LootLab.u")
            self.assertEqual((system/"Postal2.ini").read_bytes(),cfg)
            self.assertIn("QuickLoad",(system/"User.ini").read_text())
            self.assertEqual((system/"Archipelago.u").read_bytes(),b"release")
            self.assertEqual((copied/"Archipelago.u").read_bytes(),b"debug")
            self.assertNotIn("APPassword",(copied/"Postal2.ini").read_text())
            self.assertIn(r"SavePath=..\Save",(copied/"Postal2.ini").read_text())
            self.assertIn("F8=LootFlag",(copied/"User.ini").read_text())


if __name__ == "__main__":
    unittest.main()
