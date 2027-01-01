"""In-logic tracker for the Postal 2 client.

Mirrors worlds.postal2 set_rules so the CommonClient can list checks that
are reachable with the items you currently hold, without Universal Tracker.
"""

from __future__ import annotations

from . import weekend
from .data import (
    DAYS,
    MAPS,
    TOKEN_UNIQUE_TO_MAP,
    ERRAND_UNIQUES,
    errand_item_name,
    errand_item_names_for_day,
    errands_for_day,
    hunt_day_index,
    pile_open_on_hunt_day,
    required_check_errand,
    requires_cop_uniform,
    strip_hunt_day,
    world_locations,
)

_LOC_META: dict[str, dict] | None = None
_ERRAND_UNIQUE_SET = set(ERRAND_UNIQUES)


def _meta() -> dict[str, dict]:
    global _LOC_META
    if _LOC_META is None:
        _LOC_META = {loc["name"]: loc for loc in world_locations(True, True, True)}
    return _LOC_META


def collected_item_names(ctx) -> set[str]:
    names: set[str] = set()
    lookup = getattr(ctx, "item_names", None)
    if lookup is None:
        return names
    for net_item in getattr(ctx, "items_received", ()):
        item_id = int(getattr(net_item, "item", 0) or 0)
        try:
            name = lookup.lookup_in_game(item_id)
        except Exception:
            name = ""
        if name:
            names.add(name)
    return names


def day_open(items: set[str], day: int, start_day: int = 0) -> bool:
    if day == start_day:
        return True
    needed = errand_item_names_for_day(day)
    if not needed:
        return False
    return any(name in items for name in needed)


def dad_reachable(items: set[str], start_day: int = 0) -> bool:
    return day_open(items, 2, start_day) and errand_item_name("VisitDad") in items


def location_in_logic(name: str, items: set[str], map_days=None, start_day: int = 0) -> bool:
    if name in weekend.BY_NAME:
        return weekend.UNLOCKS[weekend.BY_NAME[name]["chapter"]] in items
    tagged_day = hunt_day_index(name)
    name = strip_hunt_day(name)
    meta = _meta().get(name)
    unique = meta["unique"] if meta else ""
    day = int(meta["day"]) if meta else 0
    mk = ""
    if meta:
        mk = meta.get("map") or TOKEN_UNIQUE_TO_MAP.get(unique, "")
    if map_days and unique.startswith("Enter_"):
        mk = unique[6:]
        if mk in map_days:
            day = int(map_days[mk])
        else:
            vis = [int(map_days[m["key"]]) for m in MAPS
                   if m.get("visit") == mk and m["key"] in map_days]
            if vis:
                day = min(vis)
    elif mk and unique.startswith("SC_"):
        hunt = (map_days or {}).get(mk, tagged_day)
        if hunt is not None:
            day = int(hunt)
            if not pile_open_on_hunt_day(unique, day):
                return False
    if not day_open(items, day, start_day):
        return False
    need = errand_item_name(unique) if unique else ""
    if need and need not in items:
        return False
    if unique in ("PickupLaundry", "BreweryRestore") and not dad_reachable(items, start_day):
        return False
    if unique == "FridayHome" or name == "Home - End of the Week":
        for friday in errands_for_day(4, for_sleep=False):
            if not location_in_logic(friday, items, map_days, start_day):
                return False
    required = required_check_errand(unique)
    if required and required not in items:
        return False
    if requires_cop_uniform(name) and "Cop Uniform" not in items:
        return False
    return True


def remaining_locations(ctx) -> set[int]:
    """Include campaign work even if another slot already collected its reward."""
    missing = set(getattr(ctx, "missing_locations", ()) or ())
    if hasattr(ctx, "pending_collected_errands"):
        missing.update(ctx.pending_collected_errands())
    return missing


def in_logic_rows(ctx) -> list[tuple[int, str]]:
    items = collected_item_names(ctx)
    slot = getattr(ctx, "slot_data", None) or {}
    map_days = slot.get("map_days") or {}
    start_day = int(slot.get("start_day", 0) or 0)
    if start_day < 0 or start_day > 4:
        start_day = 0
    rows: list[tuple[int, str]] = []
    lookup = getattr(ctx, "location_names", None)
    if lookup is None:
        return rows
    for loc_id in remaining_locations(ctx):
        try:
            name = lookup.lookup_in_game(int(loc_id))
        except Exception:
            continue
        if not name or not location_in_logic(name, items, map_days, start_day):
            continue
        tagged = hunt_day_index(name)
        if name in weekend.BY_NAME:
            day = weekend.BY_NAME[name]["day"]
        elif tagged is not None:
            day = tagged
        else:
            meta = _meta().get(strip_hunt_day(name))
            day = int(meta["day"]) if meta else 0
        rows.append((day, name))
    rows.sort(key=lambda r: (r[0], r[1].lower()))
    return rows


def tracker_summary(ctx) -> tuple[int, int, int]:
    """In-logic count, missing count, and in-logic errand checks.

    The third number is campaign errands only. Tokens, machines, and the
    Friday goal do not count.
    """
    rows = in_logic_rows(ctx)
    missing = len(remaining_locations(ctx))
    meta = _meta()
    errands = 0
    for _day, name in rows:
        loc = meta.get(strip_hunt_day(name))
        if loc and loc.get("unique") in _ERRAND_UNIQUE_SET:
            errands += 1
    return len(rows), missing, errands
