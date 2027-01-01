class APWeekendTestMap extends APWeekendMap;

var int Frames;

function RenderScreen(Canvas C)
{
    local APGameInfo G;
    Super.RenderScreen(C);
    G = APGameInfo(GetGameSingle());
    if (bLoggedPage && InStr(Caps(G.Level.GetLocalURL()), "AWTEST=1") >= 0)
    {
        Frames++;
        if (Frames == 12)
        {
            Log("AW counts " $ G.ChapterTokens(0) $ " " $ G.ChapterTokens(7) $ " " $ G.ChapterTokens(8));
            // Flush the last canvas batch before capturing the frame.
            C.Style = 1;
            C.SetDrawColor(1,1,1,255);
            C.SetPos(0,0);
            C.DrawTile(Texture'Engine.WhiteSquareTexture',1,1,0,0,1,1);
            ConsoleCommand("SHOT");
        }
        if (Frames == 18 && G.CatU.Length > 0)
        {
            G.RecordCheck(G.CatU[0]);
            G.RecordCheck(G.CatU[0]);
            Log("AW after duplicate " $ G.ChapterTokens(0));
        }
        if (Frames == 24) ConsoleCommand("QUIT");
    }
}
