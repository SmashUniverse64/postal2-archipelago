# POSTAL 2 Offline Loot Lab

Test Lootsanity world pickups locally. The lab uses the POSTAL 2 Editor installation,
a temporary game directory, and a separate debug package. The normal mod, key bindings
and saves stay in place. No seed, AP client or server is needed. The debug game
suppresses the bridge, and the private package has the AP socket open call disabled.

## Apocalypse Weekend edition

The weekend build includes every candidate, including pickups held back from seed generation. Each map has a fixed day. Press Enter to use it, or use 1 for Saturday and 2 for Sunday. The weekday examples below apply to the base game lab. Lower Paradise III disables NPCs only in automatic scans because of the engine startup loop limit. Manual mode keeps NPCs and may hit that limit.

## Start here

1. Extract the entire ZIP into a writable folder. Keep `LootLab.u` and `catalog.json`
   with the launchers. Do not install them into System or a Workshop folder.
2. Use Windows with Python 3.10+ and the Python launcher (`py -3`). Close other POSTAL 2,
   editor and UCC sessions while running the lab. Run one lab at a time.
3. Double-click **Scan-Loot.cmd** to check the full catalog. Allow several minutes.
   The launcher loads each map in a separate game process. It saves each finished
   map under `Reports/scan-YYYYMMDD-HHMMSS`.
4. Double-click **Start-Loot-Lab.cmd** and press **R**. Select a report if prompted.
   Press Enter to list uncollected checks first, type a map, ID or hint to filter,
   or enter * for all review rows. Pick a row to load its map and day near that token.
   Alternatively choose a map number and a weekday to explore freely.
5. Walk into the token to test collection. Flag suspect tokens **before** collecting
   them. Quit the game normally to save flags and return to the launcher. Leave the
   launcher open until it has processed the log.

The launcher looks for the editor in its parent folders and then in
`E:\SteamLibrary\steamapps\common\POSTAL2Editor`. Set the `POSTAL2_EDITOR` environment
variable or pass `--editor "D:\path to\POSTAL2Editor"` to choose another installation.
If a scan produces no log, close other game and editor processes before retrying.
The scan stops in that case, preserving already written results.

## Controls

| Key | Action |
| --- | --- |
| F6 | Open or close the debug Clipboard. Esc also closes it. |
| 1 | Show markers through walls. |
| 2 | Label nearby markers with their location hints. |
| 3 | Track the nearest remaining token and clear any fixed selection. |
| 4 or F7 | Select the next uncollected token and try to land facing it. |
| 5 or F8 | Flag the selected token, or the nearest when tracking is on. |
| 6 | Toggle the hunt-day override and rebuild this map's tokens. |

Numbers work with the Clipboard open. F7 and F8 also work in gameplay. Gold marks
the current target. Cyan marks other tokens and red marks flagged tokens. The HUD
shows collections, direction, height difference and distance in Unreal units.
The Clipboard shows the selected ID, location hint, map progress and test hunt day.
A blocked inspection stays on the current spot and keeps the target selected.

Manual mode starts with the pistol equipped at maximum ammo, god mode on, and
the hunt-day override on. Ammo is filled once per spawn. Rebuilding tokens
doesn't refill it. Manual mode shows the whole map catalog,
including gated piles, so you can examine closed areas. Turn the override off to enforce
the lab's fixed test schedule and normal pile restrictions. On an off-day the count
will be 0 / 0. Changing the override keeps local collections. Relaunching the map
starts a fresh inspection. The launcher records flagged IDs, hints, map, day, actual
and catalog coordinates and collection status in `Reports/flags.csv`.

## Read the scan

The default scan picks enough legal days to cover each distinct location. In this
catalog that means 29 map loads across 27 maps. West Mall runs twice because some
piles exist only on Thursday or only on Friday. Church runs on Tuesday for the
shipping container and Wednesday for the cemetery. Shared piles appear in both runs.
Use `--all-days` to test all 87 legal map and day combinations.

| File | Contents |
| --- | --- |
| summary.csv | Counts per map and weekday. Tested excludes closed and incomplete rows. |
| locations.csv | One row per distinct tested token. Filter for blank Collected days to see which never registered. |
| uncollected.csv | Review rows without a local check. Start here. |
| review.csv | Uncollected, uncertain and failed probes, with reasons. |
| results.csv | Every row including passes and day exclusions. |

| Status | Meaning |
| --- | --- |
| PASS | The Dude fit, the game found a direct or navigation route, and the local check registered. |
| REVIEW | The probe could not confirm a route or standing position, or the landing was obstructed. Check the Collected column. |
| FAILED | Missing token, overlap without registration, or inconsistent check receipts. |
| EXCLUDED | The generator closes that pile on this hunt day. |
| INCOMPLETE | Wrong map or day, timeout, or incomplete log. Rerun that map. |

The scanner probes up to 25 positions per token using the Dude's collision cylinder,
floor slope, headroom and a line trace. It asks the engine for a route from the map
entry, moves the Dude into pickup range, and verifies a local check through the
mod's pickup code. Only the current target may register. Player XYZ is the actual
position for a collection or a candidate position for a failed probe.

A navigation route is an estimate. The scanner does not walk the entire path,
solve story gates or test every jump, crouch, destructible object or alternative
entrance. A review row alone is insufficient reason to remove a token. Check it
in person. Use a normal debug-disabled playthrough to validate real progression,
saves, hints, performance and multiworld delivery.

## Command line

Run these in the extracted folder. Days are 1 for Monday through 5 for Friday.

```powershell
py -3 -B loot_lab.py --scan --map WESTMALL --day 4
py -3 -B loot_lab.py --all-days
py -3 -B loot_lab.py --map PARADE --day 2 --inspect SC_PARADE_FastFoodPickup_01
```

Use `--reports` to change the report folder. A scan exits with a nonzero code
on failure or incomplete runs. REVIEW alone leaves a successful exit code.

## Rebuild from source

From the Archipelago repository root run these separately, in order.

```powershell
py -3 -B tools/loot_debug/test_lab.py
py -3 -B tools/loot_debug/smoke.py
py -3 -B tools/loot_debug/build.py
```

The first command runs offline regression tests. The second builds a temporary
instrumented package and exercises the Clipboard on Parade. The third generates
the catalog from the current AP world and compiles the offline game with UCC.
The launchable folder and ZIP are in `dist`. Rebuild after catalog or mod changes.
The regular release does not include the debug classes.
