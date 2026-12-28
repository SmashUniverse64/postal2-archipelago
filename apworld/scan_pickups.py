#!/usr/bin/env python3
"""Audit the stable AP catalog against POSTAL 2 map exports without rewriting IDs.

Run python apworld/scan_pickups.py [--maps path/to/Maps]. For a missing actor
append a row to ADDITIONAL_SCROUNGE_CATALOG and a matching HINT_LABELS entry.
For a moved actor update the existing coordinates in place.
"""

from __future__ import annotations

import argparse
from collections import Counter
import importlib
from pathlib import Path
import struct
import sys
import types

ROOT = Path(__file__).resolve().parent
MAPS_DIR = ROOT.parent.parent / "Maps"

# Errand pickups, transfer-only cats, and unused xPatch cans. Legacy can rows
# still reserve AP IDs and their positions are checked, but they never roll.
SKIP_CLASSES = {
    "PaycheckPickup", "MilkPickup", "LibraryBookPickup", "ClipboardPickup",
    "CitationPickup", "GiftPickup", "TreePickup", "ParcelPickup",
    "AlternatorPickup", "SteakPickup", "KrotchyPickup", "NapalmPickupErrand",
    "PillsPickup", "GaryBookPickup", "CatPickup", "PickupCash",
    "CrackColaPickup",
}


def load_data():
    # The real package initializer needs the Archipelago runtime.
    package = types.ModuleType("_postal2_audit")
    package.__path__ = [str(ROOT / "postal2")]
    sys.modules[package.__name__] = package
    return importlib.import_module(f"{package.__name__}.data")


def compact(data: bytes, off: int) -> tuple[int, int]:
    b = data[off]
    off += 1
    neg = bool(b & 0x80)
    v = b & 0x3F
    if b & 0x40:
        shift = 6
        while True:
            b = data[off]
            off += 1
            v |= (b & 0x7F) << shift
            shift += 7
            if not (b & 0x80):
                break
    return (-v if neg else v), off


def parse_names(data: bytes, no: int, nc: int) -> list[str]:
    off = no
    names = []
    for _ in range(nc):
        ln, off = compact(data, off)
        size = -2 * ln if ln < 0 else ln
        raw = data[off:off + size]
        off += size + 4
        names.append(raw.decode("utf-16le" if ln < 0 else "latin1").rstrip("\0"))
    return names


def xyz_from_serial(blob: bytes, names: list[str], flags: int) -> tuple[float, float, float]:
    """Read the tagged Actor.Location vector, ignoring ColLocation and PrePivot."""
    off = 0
    if flags & 0x02000000:  # RF_HasStack
        node, off = compact(blob, off)
        _, off = compact(blob, off)  # StateNode
        off += 12  # probe mask and latent action
        if node:
            _, off = compact(blob, off)

    while off < len(blob):
        index, off = compact(blob, off)
        name = names[index]
        if name == "None":
            break
        info = blob[off]
        off += 1
        kind = info & 15
        if kind == 10:  # StructProperty
            struct_index, off = compact(blob, off)
        size_code = (info >> 4) & 7
        if size_code < 5:
            size = (1, 2, 4, 12, 16)[size_code]
        else:
            width = 1 << (size_code - 5)
            size = int.from_bytes(blob[off:off + width], "little")
            off += width
        if kind == 3:  # BoolProperty still has a size field but no payload.
            continue
        if info & 128:  # serialized array index
            off += 1 if blob[off] < 128 else (2 if blob[off] < 192 else 4)
        if name == "Location":
            if kind != 10 or names[struct_index] != "Vector" or size != 12:
                raise ValueError("Unexpected Location property type")
            x, y, z = struct.unpack_from("<fff", blob, off)
            return round(x, 1), round(y, 1), round(z, 1)
        off += size
    raise ValueError("Pickup has no Location property")


def dump_map(path: Path) -> list[tuple[str, str, tuple[float, float, float]]]:
    data = path.read_bytes()
    magic, ver, lic = struct.unpack_from("<IHH", data, 0)
    if magic != 0x9E2A83C1:
        raise ValueError(path)
    flags, nc, no, ec, eo, ic, io = struct.unpack_from("<IIIIIII", data, 8)
    names = parse_names(data, no, nc)
    off = io
    imps = []
    for _ in range(ic):
        _pkg, off = compact(data, off)
        _cls, off = compact(data, off)
        _outer = struct.unpack_from("<i", data, off)[0]
        off += 4
        oname, off = compact(data, off)
        imps.append(names[oname] if 0 <= oname < len(names) else str(oname))
    off = eo
    out = []
    for _ in range(ec):
        cls, off = compact(data, off)
        _sup, off = compact(data, off)
        _outer = struct.unpack_from("<i", data, off)[0]
        off += 4
        ni, off = compact(data, off)
        _flags = struct.unpack_from("<I", data, off)[0]
        off += 4
        size, off = compact(data, off)
        if size <= 0:
            continue
        serial, off = compact(data, off)
        cname = "None"
        if cls < 0:
            ii = -cls - 1
            if 0 <= ii < len(imps):
                cname = imps[ii]
        if "pickup" not in cname.lower():
            continue
        try:
            loc = xyz_from_serial(data[serial:serial + size], names, _flags)
        except (IndexError, ValueError, struct.error) as exc:
            raise ValueError(f"{path.name}: {names[ni]}: {exc}") from exc
        out.append((cname, names[ni], loc))
    return out


def audit(directory: Path, data) -> list[str]:
    files = {p.stem.upper(): p for p in directory.glob("*.[fF][uU][kK]")}
    rows = data.SCROUNGE_CATALOG + data.EXTRA_SCROUNGE_CATALOG
    remaining = Counter((e["map"], e["cls"], e["x"], e["y"], e["z"]) for e in rows)
    errors = []
    total = excluded = 0
    for m in data.MAPS:
        key = m["key"]
        if key not in files:
            raise FileNotFoundError(directory / (key + ".fuk"))
        actors = dump_map(files[key])
        total += len(actors)
        for cls, actor, xyz in actors:
            spot = (key, cls, *xyz)
            if remaining[spot]:
                remaining[spot] -= 1
            elif (key in data.UNPLAYABLE_MAPS or cls in SKIP_CLASSES
                  or (key, cls) == ("BREWERY", "GimpClothesPickup")
                  or data.is_blocked_scrounge(*spot)):
                excluded += 1
            else:
                errors.append(f"Missing: {key} {actor} ({cls}) at {xyz}")
    for spot in remaining.elements():
        errors.append(f"No matching actor: {spot}")
    print(f"{len(data.MAPS)} maps, {total} pickup actors, {len(rows)} catalog rows, "
          f"{excluded} actors outside the catalog by design")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--maps", type=Path, default=MAPS_DIR)
    args = parser.parse_args()
    errors = audit(args.maps, load_data())
    for message in errors:
        print(message)
    print(f"{len(errors)} discrepancies")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
