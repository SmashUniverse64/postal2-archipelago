class APDebugHUD extends APHUD;

// HUD projection deliberately ignores occlusion in reveal mode.
simulated function DrawHUD(canvas C)
{
    local APDebugGame G;
    local Pawn Dude;
    local vector Eye, Dir, Side, Up, V, Screen;
    local int i, Target, Row, n;
    local float X, Y, D, LastX[48], LastY[48], Width, Height;
    local string S, Turn;
    local Font Saved;

    Super.DrawHUD(C);
    G = APDebugGame(Level.Game);
    if (G == None || G.bScan || PlayerOwner == None || PlayerOwner.Pawn == None
        || (G.Board != None && G.Board.IsRunning()))
        return;
    Dude = PlayerOwner.Pawn;
    Eye = Dude.Location;
    Eye.Z += Dude.EyeHeight;
    GetAxes(PlayerOwner.Rotation,Dir,Side,Up);
    Saved = C.Font;
    C.Font = C.MedFont;
    C.Style = 1;
    C.SetDrawColor(255,210,65);
    C.SetPos(16,C.ClipY*0.15);
    C.DrawText("OFFLINE   /   LOOT LAB     "$G.Collected$" / "$G.CatU.Length$"     F6  Clipboard     F7  Next     F8  Flag",false);
    Target = G.TargetIndex();
    if (Target >= 0 && (G.bCompass || G.Selected == Target))
    {
        V = G.Piles[Target].Location - Eye;
        D = VSize(V);
        Turn = "Ahead";
        if ((V dot Dir)<0)
            Turn = "Behind";
        if ((V dot Side)>D*0.18)
            Turn = Turn$" right";
        else if ((V dot Side)< -D*0.18)
            Turn = Turn$" left";
        if (V.Z > 110)
            Turn = Turn$" / above";
        if (V.Z < -110)
            Turn = Turn$" / below";
        C.SetPos(16,C.ClipY*0.15+21);
        C.SetDrawColor(255,255,255);
        S = Turn$"   "$int(D)$" uu";
        if (G.bNames)
            S = S$"   "$G.Hints[Target];
        C.DrawText(S,false);
    }
    if (G.NoteUntil > Level.TimeSeconds)
    {
        C.SetDrawColor(110,255,174);
        C.SetPos(16,C.ClipY*0.15+42);
        C.DrawText(G.Note,false);
    }
    for (i=0; i<G.Piles.Length; i++)
    {
        if (!G.Available(i) || (!G.bReveal && !G.bNames && i != Target))
            continue;
        V = G.Piles[i].Location - Eye;
        if ((V dot Dir)<=0 || (!G.bReveal && !FastTrace(G.Piles[i].Location,Eye)))
            continue;
        Screen = C.WorldToScreen(G.Piles[i].Location);
        X = Screen.X;
        Y = Screen.Y;
        if (X<4 || X>C.ClipX-8 || Y<6 || Y>C.ClipY-12)
            continue;
        if (i == Target && (G.bCompass || G.Selected == i))
            C.SetDrawColor(255,212,35);
        else if (G.Flagged[i] != 0)
            C.SetDrawColor(255,98,92);
        else
            C.SetDrawColor(110,245,255);
        C.SetPos(X-4,Y-6);
        C.DrawText("+",false);
        if (!G.bNames || n>=48 || VSize(V)>1900)
            continue;
        S = G.Hints[i];
        C.TextSize(S,Width,Height);
        X = FClamp(X-Width/2,4,FMax(4,C.ClipX-Width-4));
        Y -= Height+5;
        for (Row=0; Row<n; Row++)
            if (Abs(X-LastX[Row]) < Width+8 && Abs(Y-LastY[Row]) < Height+3)
                break;
        if (Row<n || Y<6)
            continue;
        LastX[n] = X;
        LastY[n] = Y;
        n++;
        C.SetPos(X,Y);
        C.DrawText(S,false);
    }
    C.Font = Saved;
}
