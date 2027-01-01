"""Build the isolated developer package with the editor's UCC. No installed files change."""
import argparse
import importlib
import json
from pathlib import Path
import random
import shutil
import subprocess
import sys
import tempfile
import zipfile

import loot_lab as lab

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'apworld'))
import scan_pickups

def catalog():
    data = scan_pickups.load_data()
    hints = importlib.import_module(data.__package__ + '.hint_names')
    rng = random.Random(1200)
    schedule = data.choose_map_days(rng)
    rows = data.choose_scrounge(rng, lootsanity=True)
    maps = {}
    for m in data.MAPS:
        k = m['key']
        if k not in schedule:
            continue
        days = [m['day']] if k in data.ONE_SHOT_MAPS else list(range(m['day'], 5))
        entries = []
        for e in rows:
            if e['map'] != k:
                continue
            u = e['unique']
            hint = hints.HINT_BY_UNIQUE[u].split(' - ', 1)[1]
            allowed = [i for i in days if data.pile_open_on_hunt_day(u, i)]
            if not allowed or '"' in hint or '\\' in hint:
                raise ValueError((u, hint, allowed))
            entries.append(dict(key=u, cls=e['cls'], hint=hint, days=allowed,
                                xyz=[e[axis] for axis in 'xyz']))
        maps[k] = dict(name=hints.MAP_PREFIX[k], days=days, hunt=schedule[k],
                       rows=sorted(entries, key=lambda r:r['key']))
    return maps

def weekend_catalog():
    aw = importlib.import_module(scan_pickups.load_data().__package__ + '.weekend')
    maps = {}
    for e in aw.catalog():
        key, day = e['map'], e['day'] - 5
        m = maps.setdefault(key, dict(name=aw.MAP_LABEL[key], days=[day], hunt=day, rows=[]))
        m['rows'].append(dict(key=e['unique'], cls=e['cls'], hint=e['name'].split(' - ',1)[1],
                              days=[day], xyz=[e[a] for a in 'xyz']))
    return maps

def code(maps, weekend=False):
    # UE2 bytecode has 16-bit branch offsets. Only generate/load the current map.
    result = ['class APLootLab extends APDebugGame;']
    if weekend:
        result += ['function int WeekendDay() { return Super.WeekendDay()-5; }',
                   'function bool MissionOpen(int i) { return i >= 0; }',
                   'function bool IsWeekend() { return true; }',
                   'function bool WeekendOnlyGame() { return true; }',
                   'function bool WeekendGame() { return true; }']
    dispatch = ['function LoadMapLoot(string K)', '{']
    for i, (k, m) in enumerate(maps.items()):
        dispatch.append(f'    if (K ~= "{k}") {{ Hunt = {m["hunt"]}; Load{i}(); return; }}')
        result.extend([f'function Load{i}()', '{'])
        for e in m['rows']:
            mask = sum(1 << day for day in e['days'])
            xyz = ','.join(str(round(v)) for v in e['xyz'])
            result.append(f'    AddPile("{e["key"]}","{e["cls"]}","{e["hint"]}",{mask},{xyz});')
        result.append('}')
    return '\n'.join(result + dispatch + ['}', ''])

def build(editor, root, dest, weekend=False):
    maps = weekend_catalog() if weekend else catalog()
    system = lab.prepare(root, editor, None)
    pkg = root/'Archipelago'
    for name in ['Classes','Textures','Sounds','Models']:
        shutil.copytree(ROOT/name, pkg/name)
    # Defense in depth: disable socket opening even if a different game type
    # starts in this private copy or someone tries to spawn APLink directly.
    link = pkg/'Classes/APLink.uc'
    text = link.read_text(encoding='latin1')
    if text.count('if (!Open(Addr))') != 1:
        raise ValueError('Review APLink connection code before building the lab.')
    link.write_text(text.replace('if (!Open(Addr))','if (true)'),encoding='latin1')
    for path in (lab.HERE/'Classes').glob('*.uc'):
        shutil.copy2(path, pkg/'Classes')
    (pkg/'Classes/APLootLab.uc').write_text(code(maps, weekend), encoding='ascii')
    proc = subprocess.run([str(system/'UCC.exe'),'make','-unattended','-NoBind'],
                          cwd=system, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          creationflags=subprocess.CREATE_NO_WINDOW, timeout=150)
    output = proc.stdout.decode('latin1')
    logfile = system/'UCC.log'
    if logfile.exists():
        for line in logfile.read_text(encoding='latin1').splitlines():
            if line.startswith(('Warning:', 'Error:')):
                print(line)
    print('\n'.join(line for line in output.splitlines() if 'warning' in line.lower() or 'error' in line.lower()))
    if proc.returncode or not (system/'Archipelago.u').is_file():
        raise RuntimeError('UCC failed.\n'+output[-1500:])
    dest.mkdir(parents=True,exist_ok=True)
    shutil.copy2(system/'Archipelago.u',dest/'LootLab.u')
    (dest/'catalog.json').write_text(json.dumps(maps,indent=2),encoding='utf-8')
    package(dest, weekend)

def package(dest, weekend=False):
    names = ['loot_lab.py','Start-Loot-Lab.cmd','Scan-Loot.cmd','README.md']
    for name in names:
        shutil.copy2(lab.HERE/name,dest/name)
    notice = ROOT/'Textures'/'APPetitionInk-OFL.txt'
    shutil.copy2(notice,dest)
    with zipfile.ZipFile(Path(str(dest)+'.zip'),
                         'w',zipfile.ZIP_DEFLATED) as z:
        for name in names+['catalog.json','LootLab.u',notice.name]:
            z.write(dest/name,'LootLab/'+name)
    print('Built',dest)

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--editor',type=Path,default=ROOT.parent)
    parser.add_argument('--out',type=Path)
    parser.add_argument('--weekend',action='store_true')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='P2LootBuild-') as folder:
        out = args.out or ROOT/'dist'/('AW-Loot-Lab' if args.weekend else 'Postal2-1.2.0-Loot-Lab')
        build(args.editor.resolve(),Path(folder),out.resolve(),args.weekend)
