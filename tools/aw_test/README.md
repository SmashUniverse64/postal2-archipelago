# Apocalypse Weekend map prototype

Run **Weekend-Map.cmd** on Windows from the source checkout inside POSTAL2Editor (5100). Python 3.10 or later is required. It compiles the mod with a local test game type and starts Hospital. Activate the Town Map in inventory to view both days. Missions are written in red and crossed out when complete. A small blue circle marks the current unfinished chapter.

This is a local preview. It uses a temporary copy of the editor and removes its saves on exit. No AP client, seed or Workshop upload is involved. Keep the game open for the whole test.

## How the tracker works

The first pass groups the Training Camp and Military Base sequences into one chapter each. Only a forward exit from the last map in a chapter counts. The Cow Pasture movie and direct exit both count for the same chapter. A return trip to the pasture or an internal Military Base transition awards nothing. Chapter order and labels are provisional.

The offline game simulates the mission unlocks and Lootsanity catalog using the same recorded checks and token counters as the connected game. The numbers under the AP icons show remaining pickups across each chapter, including cleared chapters. Locked missions appear in gray. The smoke test leaves Publisher Offices locked.

## Campaign selection

Set `campaign` in the Postal 2 YAML. The default `postal_2` plays the weekdays. Choose `apocalypse_weekend` for Hospital through Bridge, or `a_week_in_paradise` to combine both pools. The starting day only affects weekdays. Hospital starts unlocked. Each later chapter requires its own mission item. Shared weapons and consumables remain available. Machine checks currently cover weekday maps only.

Time Warp uses 6 for Saturday and 7 for Sunday. In a combined game, use 8 for weekday story maps. Finish all selected missions and, if weekdays are enabled, finish the errands and return home. Live multiworld progression and free-roam revisits still need playtesting.

## Map audit

Run `py -3 -B apworld/scan_weekend.py` to compare the 21 playable maps and three movie maps with the saved catalog. Use `--refresh` to update positions while preserving row IDs. Build the independent geometry tester with `py -3 -B tools/loot_debug/build.py --weekend`. This includes candidates excluded by aw_review.py so they can be retested. Lower Paradise III suppresses NPCs during automatic probes to avoid the engine startup limit. The lab tests collision and checks navigation paths where available. It cannot prove normal access past scripted doors or one-way exits.

## Developer checks

Run these from the project root.

- `py -3 -B tools/aw_test/run.py --compile-only` builds the test package.
- `py -3 -B tools/aw_test/run.py --smoke` simulates the Hospital exit and checks the map shows 12 remaining after travel to Lower Paradise.
- `py -3 -B tools/aw_test/run.py --map VincesHouse` previews a different map directly. Direct entry does not simulate earlier missions or Sunday inventory.
