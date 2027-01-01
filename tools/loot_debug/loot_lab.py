"""Offline Loot Lab launcher and scan report writer. Python 3.10+, Windows."""
import argparse
from collections import Counter
import csv
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
DAYS = ['Monday','Tuesday','Wednesday','Thursday','Friday']

def prepare(root, editor, binary):
    system = root/'System'
    for sub in ('System','Save','Cache','Maps','KarmaData'):
        (root/sub).mkdir(parents=True,exist_ok=True)
    for f in (editor/'System').iterdir():
        if not f.is_file() or f.name.lower() in ('archipelago.u','archipelago.int','savedgameinfo.ini'):
            continue
        if f.suffix.lower() in ('.u','.int','.ini','.dll','.manifest','.dat') or f.name.lower() in ('postal2.exe','ucc.exe'):
            shutil.copy2(f,system)
    for f in (editor/'KarmaData').glob('*.ka'):
        shutil.copy2(f,root/'KarmaData')
    for name,default in [('Postal2.ini','Default.ini'),('User.ini','DefUser.ini')]:
        if not (system/name).exists():
            shutil.copyfile(system/default,system/name)
    for name in ('Default.ini','Postal2.ini'):
        path = system/name
        text = path.read_bytes().decode('latin1')
        for sub in ('Maps','Textures','StaticMeshes','Animations','Music','Sounds','Prefabs'):
            text = text.replace('Paths=..\\'+sub,'Paths='+str(editor/sub))
        text = re.sub(r'(?im)^(?:APPassword|APServer|APSlot|CompanionHost|CompanionPort)=.*\n?', '', text)
        text = re.sub(r'(?im)^WindowedViewportX=\d+', 'WindowedViewportX=1280',text)
        text = re.sub(r'(?im)^WindowedViewportY=\d+', 'WindowedViewportY=720',text)
        text = re.sub(r'(?im)^SavePath=.*$',lambda m:'SavePath=..\\Save',text)
        if not binary and not re.search(r'(?im)^EditPackages=Archipelago\s*$',text):
            # Load dependencies before the mod, including on a fresh editor install.
            packages = list(re.finditer(r'(?im)^EditPackages=[^\r\n]+',text))
            if not packages:
                raise ValueError(f'No editor packages found in {name}')
            end = packages[-1].end()
            text = text[:end]+'\r\nEditPackages=Archipelago'+text[end:]
        path.write_bytes(text.encode('latin1'))
    if binary:
        shutil.copy2(binary,system/'Archipelago.u')
        path = system/'User.ini'
        text = path.read_bytes().decode('latin1')
        for key,cmd in [('F6','LootBoard'),('F7','LootNext'),('F8','LootFlag')]:
            text,n = re.subn(r'(?im)^'+key+'=[^\r\n]*',key+'='+cmd,text)
            if not n:
                text = re.sub(r'(?im)^\[Engine.Input\]', '[Engine.Input]\r\n'+key+'='+cmd,text,count=1)
        path.write_bytes(text.encode('latin1'))
    return system

def run(system, key, day, scan, inspect='', *, smoke=False):
    url = f'{key}.fuk?Game=Archipelago.APLootLab?SetDay={day+1}?LootScan={int(scan)}'
    if inspect:
        url += '?Inspect='+inspect
    log = system / (f'Lab-{key}-{day}.log')
    if log.exists():
        log.unlink()
    args = [str(system/'Postal2.exe'),url,'-windowed','-unattended','-nosplash','-nohomedir','-log='+log.name]
    startup = subprocess.STARTUPINFO()
    if scan or smoke:
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE
        args += ['-nosound']
    with subprocess.Popen(args,cwd=system,startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW) as child:
        try:
            child.wait(timeout=100 if scan or smoke else None)
        except subprocess.TimeoutExpired:
            child.terminate()
            child.wait()
        except BaseException:
            child.terminate()
            child.wait()
            raise
    text = log.read_text(encoding='latin1') if log.is_file() else ''
    if not text:
        raise RuntimeError(f'{key} produced no log (exit {child.returncode}). '
                           'Close other POSTAL 2 or UCC instances and retry.')
    return text

FIELDS = ['Status','Map','Day','Hint','Reason','Route','Collected','Key','Token XYZ','Player XYZ','Catalog XYZ','Map key']

def plan(maps, selected=None, day=None, all_days=False):
    for key, m in maps.items():
        if selected and key != selected:
            continue
        if day is not None:
            if day not in m['days']:
                raise ValueError('That day is outside the playable hunt schedule for '+m['name'])
            yield key,day
            continue
        if all_days:
            for i in m['days']:
                yield key,i
            continue
        # Cover every distinct pile. Test the busiest day first, then any
        # mutually exclusive areas (e.g. West Mall Thursday and Friday).
        remaining = {e['key'] for e in m['rows']}
        candidates = {i:{e['key'] for e in m['rows'] if i in e['days']} for i in m['days']}
        while remaining:
            chosen = max(candidates,key=lambda i:(len(remaining & candidates[i]),i==m['hunt']))
            if not (remaining & candidates[chosen]):
                raise ValueError('No test day for '+str(remaining))
            yield key,chosen
            remaining -= candidates[chosen]

def events(log):
    return [line.split('LOOT|',1)[1].split('|') for line in log.splitlines() if 'LOOT|' in line]

def report(log,key,m,day):
    expected = [e for e in m['rows'] if day in e['days']]
    lines = events(log)
    started = [r for r in lines if r[0]=='BEGIN'] == [['BEGIN',key,str(day),str(len(expected))]]
    checked = [row[1] for row in lines if row[0]=='CHECK' and len(row)==2]
    results = [r for r in lines if r[0]=='RESULT' and len(r)==7]
    probes = {r[1]:r for r in results}
    complete = (['END',key,str(len(expected)),str(len(checked))] in lines
                and len(results)==len(expected) and set(probes)=={e['key'] for e in expected}
                and set(checked) <= set(probes) and not any(r[0]=='ABORT' for r in lines))
    for e in m['rows']:
        u = e['key']
        route = goal = spot = ''
        if day not in e['days']:
            status,reason = 'EXCLUDED','Closed by hunt-day rules'
        elif not started:
            status,reason = 'INCOMPLETE','Wrong day or map failed to initialize'
        elif u not in probes:
            status,reason = 'INCOMPLETE','No probe result'
        else:
            _,_,status,reason,route,spot,goal = probes[u]
            if status not in ('PASS','REVIEW','FAILED'):
                status,reason = 'INCOMPLETE','Unknown probe result'
            elif checked.count(u)>1 or (status=='PASS' and u not in checked):
                status,reason = 'FAILED','Inconsistent local check receipt'
            elif not complete and status!='FAILED':
                status,reason = 'INCOMPLETE','Run did not finish cleanly'
            elif status=='PASS' and route not in ('direct','path'):
                status,reason = 'REVIEW','Collected but route uncertain'
        yield [status,m['name'],DAYS[day],e['hint'],reason,route,'yes' if u in checked else 'no',
               u,goal,spot,','.join(str(v) for v in e['xyz']),key]

def save_csv(path,rows,append=False):
    header = not append or not path.exists()
    with path.open('a' if append else 'w',newline='',encoding='utf-8-sig') as f:
        writer = csv.writer(f)
        if header:
            writer.writerow(FIELDS)
        writer.writerows(rows)

def save_review(folder,rows):
    review_rows = [r for r in rows if r[0] not in ('PASS','EXCLUDED')]
    review_rows.sort(key=lambda r:(r[0], r[6], r[1], r[2], r[3]))
    save_csv(folder/'review.csv',review_rows)
    save_csv(folder/'uncollected.csv',[r for r in review_rows if r[6]=='no'])
    counts = {}
    locations = {}
    for row in rows:
        status,area,day = row[:3]
        group = counts.setdefault((area,day),Counter())
        group[status] += 1
        if status not in ('INCOMPLETE','EXCLUDED'):
            locations.setdefault(row[7],[]).append(row)
            group['Tested'] += 1
            if row[6]=='yes':
                group['Collected'] += 1
    with (folder/'summary.csv').open('w',newline='',encoding='utf-8-sig') as f:
        writer = csv.writer(f)
        fields = ['Tested','Collected','PASS','REVIEW','FAILED','INCOMPLETE','EXCLUDED']
        writer.writerow(['Map','Day',*fields])
        for (area,day),group in counts.items():
            writer.writerow([area,day,*(group[field] for field in fields)])
    with (folder/'locations.csv').open('w',newline='',encoding='utf-8-sig') as f:
        writer = csv.writer(f)
        writer.writerow(['Map','Hint','Key','Tested days','Collected days','Passed days','Review or failed days'])
        for key,probes in locations.items():
            writer.writerow([probes[0][1],probes[0][3],key,
                             ', '.join(r[2] for r in probes),
                             ', '.join(r[2] for r in probes if r[6]=='yes'),
                             ', '.join(r[2] for r in probes if r[0]=='PASS'),
                             ', '.join(r[2] for r in probes if r[0]!='PASS')])

def scan_maps(system,maps,tasks,folder):
    rows = []
    folder.mkdir(parents=True,exist_ok=True)
    for number,(key,day) in enumerate(tasks,1):
        print(f'[{number}/{len(tasks)}] {maps[key]["name"]} / {DAYS[day]}',flush=True)
        log = run(system,key,day,True)
        batch = list(report(log,key,maps[key],day))
        print(dict(Counter(r[0] for r in batch)),flush=True)
        rows.extend(batch)
        save_csv(folder/'results.csv',batch,True)
        if any(r[0]=='INCOMPLETE' for r in batch):
            (folder/f'{key}-{day}-diagnostics.txt').write_text('\n'.join(
                line for line in log.splitlines() if 'LOOT|' in line or line.startswith('Critical:')),
                encoding='utf-8')
        save_review(folder,rows)
    print('Results:',folder)
    print(dict(Counter(r[0] for r in rows)))
    tested = {r[7] for r in rows if r[0] not in ('INCOMPLETE','EXCLUDED')}
    collected = {r[7] for r in rows if r[6]=='yes' and r[7] in tested}
    print('Distinct locations tested:',len(tested))
    print('Collected at least once:',len(collected),' / Never collected:',len(tested-collected))
    return rows

def manual(system,maps,key,day,target,folder):
    m = maps[key]
    print(m['name'],'/',DAYS[day],'- F6 opens the Clipboard. Quit the game to return here.',flush=True)
    log = run(system,key,day,False,target)
    info = events(log)
    begin = next((r for r in info if r[0]=='BEGIN'),None)
    if not begin or begin[1:3]!=[key,str(day)]:
        raise RuntimeError('The requested map and day did not initialize.')
    lookup = {e['key']:e for e in m['rows']}
    flags = []
    seen = set()
    for r in info:
        if (r[0]=='FLAG' and len(r)==4 and r[1] in lookup and r[1] not in seen
                and r[3]==str(day)):
            seen.add(r[1])
            e = lookup[r[1]]
            flags.append(['FLAGGED',m['name'],DAYS[int(r[3])],e['hint'],'Manual inspection','',
                          'yes' if ['CHECK',r[1]] in info else 'no',r[1],r[2],'',
                          ','.join(str(v) for v in e['xyz']),key])
    if flags:
        save_csv(folder/'flags.csv',flags,True)
        print('Flags saved in',folder/'flags.csv')
    print(sum(r[0]=='CHECK' for r in info),'local collections.',len(flags),'flags.')

def select_map(maps):
    keys = list(maps)
    for n,k in enumerate(keys,1):
        print(f'{n:2}  {maps[k]["name"]:<26} {len(maps[k]["rows"]):3} piles')
    while True:
        entry = input('Map number, R to review a scan, or Q to finish > ').strip().upper()
        if entry in ('Q','R'):
            return entry
        if entry.isdigit() and 1<=int(entry)<=len(keys):
            return keys[int(entry)-1]

def select_day(m):
    print('Test hunt:',DAYS[m['hunt']],'/ Override starts ON.')
    while True:
        choice = input(', '.join(f'{i} {d}' for i, d in enumerate(DAYS, 1)) + ', Enter for test hunt > ').strip()
        if not choice:
            return m['hunt']
        if choice.isdigit() and 1 <= int(choice) <= len(DAYS):
            return int(choice)-1

def review(folder,maps):
    files = sorted(folder.glob('scan-*/review.csv'),reverse=True)
    if not files:
        print('Run Scan-Loot.cmd first.')
        return None
    path = files[0]
    if len(files)>1:
        for n,file in enumerate(files,1):
            print(n,file.parent.name)
        choice = input('Scan number, or Enter for latest > ').strip()
        if choice.isdigit() and 1<=int(choice)<=len(files):
            path = files[int(choice)-1]
    with path.open(encoding='utf-8-sig',newline='') as f:
        rows = list(csv.DictReader(f))
    if not rows:
        print('No flagged scan results.')
        return None
    # Use corrected hints when reopening older scans without rewriting the report.
    hints = {(k, e['key']): e['hint'] for k, m in maps.items() for e in m['rows']}
    for r in rows:
        r['Hint'] = hints.get((r['Map key'], r['Key']), r['Hint'])
    print(f"{len(rows)} to review, {sum(r['Collected']=='no' for r in rows)} without a collection.")
    query = input('Filter by map, ID or hint, * for all, Enter for uncollected > ').strip().lower()
    if not query:
        rows = [r for r in rows if r['Collected']=='no']
    elif query!='*':
        rows = [r for r in rows if query in ' '.join(r[k] for k in ('Map','Key','Hint')).lower()]
    if not rows:
        print('No matches.')
        return None
    start = 0
    while True:
        for n,r in enumerate(rows[start:start+15],start+1):
            print(n,r['Map'],r['Day'],r['Hint'],'-',r['Reason'])
        choice = input(f'{len(rows)} matches. Row number, N next, P previous, Enter to return > ').strip().upper()
        if not choice:
            return None
        if choice=='N' and start+15<len(rows):
            start += 15
        if choice=='P':
            start = max(0,start-15)
        if choice.isdigit() and 1<=int(choice)<=len(rows):
            r = rows[int(choice)-1]
            k = r['Map key']
            if k in maps and r['Day'] in DAYS and any(e['key']==r['Key'] for e in maps[k]['rows']):
                return k,DAYS.index(r['Day']),r['Key']
            print('This row does not match the installed catalog.')
            return None

def main():
    maps = json.loads((HERE/'catalog.json').read_text(encoding='utf-8'))
    if 'HOSPITAL' in maps:
        DAYS[:] = ['Saturday', 'Sunday']
    parser = argparse.ArgumentParser(description=__doc__)
    default_editor = next((p for p in HERE.parents if (p/'System/Postal2.exe').is_file()),
                          Path(r'E:\SteamLibrary\steamapps\common\POSTAL2Editor'))
    parser.add_argument('--editor',type=Path,default=Path(os.environ.get('POSTAL2_EDITOR',default_editor)))
    parser.add_argument('--scan',action='store_true')
    parser.add_argument('--all-days',action='store_true')
    parser.add_argument('--map',type=str.upper)
    parser.add_argument('--day',type=int,choices=range(1,len(DAYS)+1))
    parser.add_argument('--inspect')
    parser.add_argument('--reports',type=Path,default=HERE/'Reports')
    args = parser.parse_args()
    editor = args.editor.resolve()
    if not (editor/'System/Postal2.exe').is_file():
        parser.error('Set POSTAL2_EDITOR or pass --editor with the POSTAL2Editor directory.')
    if not (HERE/'catalog.json').is_file() or not (HERE/'LootLab.u').is_file():
        parser.error('Launch from the built Loot Lab folder in dist, or run build.py first.')
    if args.map and args.map not in maps:
        parser.error('Unknown map. Choose '+', '.join(maps))
    if args.day and not args.map or args.inspect and not args.map:
        parser.error('--day and --inspect require --map')
    if args.inspect and not any(e['key']==args.inspect for e in maps[args.map]['rows']):
        parser.error('Unknown token for this map.')
    if args.all_days and args.day:
        parser.error('Choose --day or --all-days.')
    if args.inspect and (args.scan or args.all_days):
        parser.error('--inspect is only available in manual mode.')
    if args.scan and args.day and args.day-1 not in maps[args.map]['days']:
        parser.error('That day is outside the playable hunt schedule for '+maps[args.map]['name'])
    folder = args.reports.resolve()
    folder.mkdir(parents=True,exist_ok=True)
    print('Offline Loot Lab. No AP connection. Preparing temporary game files...')
    with tempfile.TemporaryDirectory(prefix='P2LootLab-') as temp:
        system = prepare(Path(temp),editor,HERE/'LootLab.u')
        day = args.day-1 if args.day else None
        if args.scan or args.all_days:
            tasks = list(plan(maps,args.map,day,args.all_days))
            run_dir = folder/time.strftime('scan-%Y%m%d-%H%M%S')
            run_dir.mkdir()
            rows = scan_maps(system,maps,tasks,run_dir)
            return int(any(r[0] in ('INCOMPLETE','FAILED') for r in rows))
        if args.map:
            manual(system,maps,args.map,day if args.day else maps[args.map]['hunt'],args.inspect,folder)
            return 0
        while True:
            key = select_map(maps)
            if key=='Q':
                return 0
            if key=='R':
                target = review(folder,maps)
                if target:
                    manual(system,maps,*target,folder)
            else:
                manual(system,maps,key,select_day(maps[key]),'',folder)

if __name__=='__main__':
    try:
        raise SystemExit(main())
    except (RuntimeError,OSError) as exc:
        raise SystemExit(str(exc))
