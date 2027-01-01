"""Build the offline AW map prototype in a disposable editor copy."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/loot_debug"))
from loot_lab import prepare


def test_catalog():
    sys.path.insert(0, str(ROOT / "apworld"))
    from scan_weekend import aw
    import random
    lines = []
    calls = ["function bool LoadBatch(int i)", "{"]
    piles = aw.choose_loot(random.Random(0), 6, True)
    for index in range(0, len(piles), 48):
        calls.append(f"if (i == {index//48}) {{ Batch{index}(); return true; }}")
        lines.extend([f"function Batch{index}()", "{"])
        for e in piles[index:index+48]:
            xyz = ",".join(str(round(e[k])) for k in "xyz")
            lines.append(f'SetMapTokenDay("{e["map"]}",{e["day"]});')
            lines.append(f'AddScroungeCatalog("{e["unique"]}","{e["cls"]}","{e["map"]}",{xyz});')
        lines.append("}")
    totals = [sum(e["chapter"] == i for e in piles) for i in (0, 7, 8)]
    return "\n".join(lines + calls + ["return false;", "}"]), totals


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--smoke", action="store_true")
    parser.add_argument("--compile-only", action="store_true")
    parser.add_argument("--map", default="Hospital")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir=ROOT) as folder:
        root = Path(folder)
        system = prepare(root, ROOT.parent, None)
        mod = root / "Archipelago"
        for part in ("Classes", "Textures", "Models", "Sounds"):
            shutil.copytree(ROOT / part, mod / part)
        shutil.copytree(Path(__file__).parent / "Classes", mod / "Classes", dirs_exist_ok=True)
        source = mod / "Classes/APWeekendTest.uc"
        code, totals = test_catalog()
        source.write_text(source.read_text().replace("// INSERT_CATALOG", code))
        build = subprocess.run([str(system / "UCC.exe"), "make", "-unattended", "-nohomedir"],
                               cwd=system, capture_output=True, timeout=100)
        print((build.stdout + build.stderr).decode("latin1")[-650:], flush=True)
        build.check_returncode()
        if args.compile_only:
            return
        url = args.map + ".fuk?Game=Archipelago.APWeekendTest?Class=GameTypes.AWPostalDude"
        cmd = [str(system / "Postal2.exe"), url, "-windowed", "-nohomedir", "-nosplash"]
        if not args.smoke:
            subprocess.run(cmd, cwd=system, check=True)
            return
        cmd += ["-unattended", "-nosound", "-forcelogflush", "-log=Weekend.log"]
        cmd[1] += "?AWTest=1"
        log = system / "Weekend.log"
        info = subprocess.STARTUPINFO()
        info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        info.wShowWindow = subprocess.SW_HIDE
        with subprocess.Popen(cmd, cwd=system, startupinfo=info) as child:
            try:
                end = time.monotonic() + 100
                while child.poll() is None and time.monotonic() < end:
                    time.sleep(1)
            finally:
                if child.poll() is None:
                    child.terminate()
                child.wait()
        for shot in root.rglob("Shot*.bmp"):
            (ROOT / "dist").mkdir(exist_ok=True)
            shutil.copy2(shot, ROOT / "dist/AW-loot.bmp")
        lines = log.read_text(encoding="latin1").splitlines()
        for line in lines:
            if "AW " in line or "Weekend map:" in line or "Critical:" in line:
                print(line[:240])
        expected = "Weekend map: chapter=1 left=12" if args.map == "Hospital" else "Weekend map: chapter="
        checks = [expected, "AW counts " + " ".join(map(str, totals)), f"AW after duplicate {totals[0]-1}"]
        if not all(any(c in line for line in lines) for c in checks) or any("Critical:" in line for line in lines):
            raise SystemExit("\n".join(lines[-12:]))


if __name__ == "__main__":
    main()
