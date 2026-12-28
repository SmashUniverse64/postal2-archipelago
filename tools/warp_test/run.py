"""Run with py -3 tools/warp_test/run.py from the editor checkout."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent / 'loot_debug'))
import loot_lab


def run(stage):
    system = loot_lab.prepare(stage, ROOT.parent, None)
    for folder in ('Classes', 'Textures', 'Sounds', 'Models'):
        shutil.copytree(ROOT / folder, stage / 'Archipelago' / folder)
    classes = stage / 'Archipelago' / 'Classes'
    shutil.copy2(HERE / 'APWarpTest.uc', classes)
    link = classes / 'APLink.uc'
    source = link.read_bytes()
    if source.count(b'if (!Open(Addr))') != 1:
        raise RuntimeError('Review offline APLink stub before testing')
    link.write_bytes(source.replace(b'if (!Open(Addr))', b'if (true)'))
    start = subprocess.STARTUPINFO()
    start.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    start.wShowWindow = subprocess.SW_HIDE
    for command in (
        ['UCC.exe', 'make', '-unattended', '-NoBind'],
        ['Postal2.exe', 'PARADE.fuk?Game=Archipelago.APWarpTest?SetDay=5',
         '-windowed', '-unattended', '-nosplash', '-nohomedir', '-nosound', '-log=Warp.log'],
    ):
        result = subprocess.run([str(system / command[0]), *command[1:]], cwd=system,
                                startupinfo=start, creationflags=subprocess.CREATE_NO_WINDOW,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=150)
        if result.returncode:
            raise RuntimeError(result.stdout.decode('latin1')[-1500:])
    log = (system / 'Warp.log').read_text(encoding='latin1')
    if 'WARPTEST finished' not in log or 'WARPTEST FAIL' in log or 'Critical:' in log:
        raise RuntimeError('\n'.join(line for line in log.splitlines() if 'WARPTEST' in line or 'Critical:' in line)
                           or 'Game exited before the test finished')
    print('Passed batch release, errand restore, early Home, final errand, warp and trailer checks.')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='APWarpTest-') as temp:
        run(Path(temp))
