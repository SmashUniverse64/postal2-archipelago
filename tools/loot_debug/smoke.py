"""Exercise the actual Clipboard while running a disposable, instrumented build."""
import shutil
import tempfile
from pathlib import Path
from unittest.mock import patch

import build
import loot_lab as lab

# Only the test build gets this input driver. A paused screen receives its
# synthetic keypresses from RenderScreen, since the level tick is suspended.
GAME = """
    if (!bScan && (Board == None || !Board.IsRunning()) && PC.CurrentScreen == None && !bJump)
    {
        if (Board == None)
        {
            // Allow the starting weapon switch to finish before opening the Clipboard.
            if (PistolWeapon(PC.Pawn.Weapon) == None || PC.Pawn.Weapon.AmmoType == None)
            {
                if (Level.TimeSeconds > 15)
                    ConsoleCommand("quit");
                return;
            }
            Log("LABTEST|PISTOL|"$PC.Pawn.Weapon.AmmoType.AmmoAmount$"|"$PC.Pawn.Weapon.AmmoType.MaxAmmo);
            PC.Pawn.Weapon.AmmoType.AmmoAmount--;
        }
        if (Board == None || !bOverrideDay || !bNames)
            PC.ConsoleCommand("LootBoard");
        else if (Selected >= 0)
        {
            Log("LABTEST|AFTER_REBUILD|"$Ammunition(PC.Pawn.FindInventoryType(class'PistolBulletAmmoInv')).AmmoAmount);
            Log("LABTEST|INSPECT|"$CatU[Selected]$"|"$Note);
            PC.ConsoleCommand("LootFlag");
            PC.ConsoleCommand("quit");
        }
    }
"""
SCREEN = """
    if (IsInState('HoldScreen') && !bPlayerWantsToEnd && bActive)
    {
        Log("LABTEST|SCREEN|"$G.bOverrideDay$"|"$G.CatU.Length);
        if (G.bOverrideDay && !G.bNames)
        {
            PressButton(IK_2);
            PressButton(IK_4);
        }
        else
        {
            if (G.bOverrideDay)
            {
                PressButton(IK_1);
                PressButton(IK_2);
                PressButton(IK_3);
                Log("LABTEST|TOGGLES|"$G.bReveal$"|"$G.bNames$"|"$G.bCompass);
            }
            PressButton(IK_6);
        }
    }
}

function PressButton(EInputKey K)
{
    local EInputAction A;
    A = IST_Press;
    KeyEvent(K,A,0);
}
"""

def smoke():
    with tempfile.TemporaryDirectory(prefix="P2LabTest-") as temp:
        root = Path(temp)
        src = root/'src'
        shutil.copytree(lab.HERE/'Classes',src/'Classes')
        for name in ('loot_lab.py','Start-Loot-Lab.cmd','Scan-Loot.cmd','README.md'):
            shutil.copy2(lab.HERE/name,src)
        game = src/'Classes/APDebugGame.uc'
        marker = '    if (!bScan)\n    {\n        if (bJump'
        assert game.read_text().count(marker) == 1
        game.write_text(game.read_text().replace(marker,GAME+marker))
        screen = src/'Classes/APDebugScreen.uc'
        screen.write_text(screen.read_text().rstrip()[:-1]+SCREEN)
        editor = build.ROOT.parent
        with patch.object(lab,'HERE',src):
            build.build(editor,root/'build',root/'test')
        system = lab.prepare(root/'play',editor,root/'test/LootLab.u')
        # Hidden process with the interactive debug logic turned on.
        log = lab.run(system,'PARADE',1,False,smoke=True).splitlines()
        for line in log:
            if 'LABTEST|' in line or 'LOOT|' in line or 'Archipelago.APDebug' in line:
                print(line)
        counts = [line.split('|')[-2:] for line in log if 'LABTEST|PISTOL|' in line]
        assert len(counts) == 1
        ammo, cap = map(int, counts[0])
        assert ammo == cap > 0
        assert any(line.endswith(f'LABTEST|AFTER_REBUILD|{cap - 1}') for line in log)
        assert any('LABTEST|TOGGLES|False|False|False' in line for line in log)
        assert any('LABTEST|SCREEN|False|0' in line for line in log)
        assert any('LABTEST|INSPECT|SC_PARADE' in line and 'Inspect  ' in line for line in log)
        assert sum('LOOT|FLAG|SC_PARADE' in line for line in log)==1

if __name__ == '__main__':
    smoke()
