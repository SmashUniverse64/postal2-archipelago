class APDebugScreen extends APStatsScreen;

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
    local APDebugGame G;
    if (!IsRunning() || IsEnding())
        return false;
    G = APDebugGame(GetGameSingle());
    if (G == None || Action != IST_Press)
        return true;
    switch(Key)
    {
        case IK_1: case IK_NumPad1: G.bReveal = !G.bReveal; break;
        case IK_2: case IK_NumPad2: G.bNames = !G.bNames; break;
        case IK_3:
        case IK_NumPad3:
            G.bCompass = !G.bCompass;
            G.Selected = -1;
            break;
        case IK_4:
        case IK_NumPad4:
        case IK_F7:
            G.NextPile();
            bPlayerWantsToEnd = true;
            break;
        case IK_5: case IK_NumPad5: case IK_F8: G.FlagTarget(); break;
        case IK_6:
        case IK_NumPad6:
            G.bOverrideDay = !G.bOverrideDay;
            G.bRebuild = true;
            bPlayerWantsToEnd = true;
            break;
        case IK_Escape:
        case IK_F6:
            bPlayerWantsToEnd = true;
            break;
    }
    return true;
}

function RenderScreen(canvas C)
{
    local APDebugGame G;
    local float W, X, Y;
    local int i;
    local string Label;
    if (!bEnableRender || MyFont == None)
        return;
    G = APDebugGame(GetGameSingle());
    if (G == None)
        return;
    DrawBackground(C);
    W = GetPlayer().GetFourByThreeResolution(C);
    X = (C.ClipX-W)/2;
    Y = START_Y;
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"LOOT LAB    /    OFFLINE",G.AreaAbbrev(G.MapKey()));
    Y += INC_Y*1.5;
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"Map completion",string(G.Collected)$" / "$G.CatU.Length);
    Y += INC_Y;
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"Today / test hunt",G.HuntDayAbbrev(G.Today)$" / "$G.HuntDayAbbrev(G.Hunt));
    Y += INC_Y*1.5;
    DrawToggle(C,W,X,0.60,Y,"[1] Reveal through walls",G.bReveal);
    DrawToggle(C,W,X,0.60,Y,"[2] Location names",G.bNames);
    DrawToggle(C,W,X,0.60,Y,"[3] Nearest token",G.bCompass);
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"[4] Inspect next token","F7");
    Y += INC_Y;
    i = G.TargetIndex();
    Label = "F8";
    if (i >= 0 && G.Flagged[i] != 0)
        Label = "Flagged";
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"[5] Flag target",Label);
    Y += INC_Y;
    DrawToggle(C,W,X,0.60,Y,"[6] Override hunt day",G.bOverrideDay);
    Y += INC_Y*0.5;
    if (i >= 0)
    {
        DrawKV(C,W,X,LEFT_START_X,0.36,Y,"Target",G.Hints[i]);
        DrawKV(C,W,X,LEFT_START_X,0.36,Y,"ID",G.CatU[i]);
    }
    else if (G.CatU.Length == 0)
        DrawKV(C,W,X,LEFT_START_X,0.36,Y,"Hunt","No tokens today. Press 6 to override.");
    else if (G.Collected == G.CatU.Length)
        DrawKV(C,W,X,LEFT_START_X,0.36,Y,"Hunt","Map complete");
    else
        DrawKV(C,W,X,LEFT_START_X,0.36,Y,"Target","Press 4 to select a token.");
    Y += INC_Y*0.5;
    DrawRow(C,W,X,LEFT_START_X,0.60,Y,"Esc to resume","");
}
