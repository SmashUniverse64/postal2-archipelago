"""Run with python apworld/test_scan_pickups.py from a checkout or the editor."""

import random
import struct
import unittest

import scan_pickups as scan


class PickupTests(unittest.TestCase):
    def test_location_near_axes_and_other_vectors(self):
        names = ["None", "Vector", "Location", "ColLocation", "bNetDirty"]
        # A true boolean with an explicit zero size, then two vectors.
        blob = b"\x04\xd3\x00\x02\x3a\x01" + struct.pack("<fff", 0, -3.25, -5)
        blob += b"\x03\x3a\x01" + struct.pack("<fff", 400, 500, 600) + b"\0"
        self.assertEqual(scan.xyz_from_serial(blob, names, 0), (0, -3.2, -5))
        with self.assertRaises(ValueError):
            scan.xyz_from_serial(blob[18:], names, 0)

    def test_recovered_piles_and_day_gates(self):
        data = scan.load_data()
        rows = data.choose_scrounge(random.Random(42), lootsanity=True)
        piles = {e["unique"]: (e["x"], e["y"], e["z"]) for e in rows}
        self.assertEqual(len(piles), 2896)
        self.assertEqual(piles["SC_GREENBELT1_MedKitPickup_12"], (65, -210, -1225))
        self.assertEqual(piles["SC_TORABORA_ShovelPickup_01"], (-1142, -568, -5))
        self.assertEqual(piles["SC_GREENBELT2_BaseballBatPickup_01"], (9012.4, 6985.5, -1241))
        self.assertFalse(data.pile_open_on_hunt_day("SC_GREENBELT2_BaseballBatPickup_01", 4))
        self.assertFalse(data.pile_open_on_hunt_day("SC_GREENBELT2_DustersPickup_01", 4))
        self.assertTrue(data.pile_open_on_hunt_day("SC_GREENBELT2_BaseballBatPickup_02", 4))
        self.assertEqual(data.map_min_day("PARADE"), 1)
        self.assertEqual(data.location_unique_to_name()["Enter_PARADE"], "Enter Earl's Elephant Farm")
        self.assertNotIn("SC_SUBURBS-2_GSelectAmmoPickup_04", piles)
        self.assertFalse(any("CrackColaPickup" in key for key in piles))

    @unittest.skipUnless(scan.MAPS_DIR.is_dir(), "POSTAL 2 maps are optional for offline tests")
    def test_editor_exports(self):
        self.assertEqual(scan.audit(scan.MAPS_DIR, scan.load_data()), [])


if __name__ == "__main__":
    unittest.main()
