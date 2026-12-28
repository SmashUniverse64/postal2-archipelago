class APDebugPlayer extends APDudePlayer;

// Home's BringUpMap script pauses the level after the opening cinematic.
// A hidden scanner has no player to dismiss it. Keep it in manual sessions.
function DisplayMapErrands(optional string SendToURL, optional bool bWantFancyFadeIn)
{
    local APDebugGame G;
    G = APDebugGame(Level.Game);
    if (G != None && G.bScan && SendToURL == "" && G.MapKey() ~= "SUBURBS-3")
        return;
    Super.DisplayMapErrands(SendToURL,bWantFancyFadeIn);
}

exec function LootBoard()
{
    local APDebugGame G;
    G = APDebugGame(Level.Game);
    if (G != None && Pawn != None)
        G.ShowClipboard(self);
}

exec function LootNext()
{
    if (APDebugGame(Level.Game) != None)
        APDebugGame(Level.Game).NextPile();
}

exec function LootFlag()
{
    if (APDebugGame(Level.Game) != None)
        APDebugGame(Level.Game).FlagTarget();
}
