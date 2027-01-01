// The town map doubles as a weekend itinerary. No vanilla errand sprites,
// trail setup or voiceovers: AW has no map texture or real errand rows.
class APWeekendMap extends APMapScreen;

#exec Texture Import File=Textures\APWeekendPaper.tga Name=APWeekendPaper Mips=On ALPHA=1 DXT=5
#exec Texture Import File=Textures\APWeekendInk.tga Name=APWeekendInk Mips=On ALPHA=1 DXT=5

var int CurrentChapter, Cleared, LastRevision;
var bool bLoggedPage;

function Show()
{
    MapInit();
    Mode = Mode_JustLooking;
    AfterFadeInScreen = 'HoldScreen';
    BackgroundTex = Texture(DynamicLoadObject("P2Misc_full.map_day1", class'Texture'));
    CurrentChapter = class'APWeekend'.static.Chapter(GetGameSingle().GetURLMap());
    LastRevision = -1;
    bLoggedPage = false;
    Start();
}

function ShuttingDown()
{
    // No player trail to restore.
}

function UpdateProgress()
{
    local APGameInfo G;
    local int Done, Total;

    G = APGameInfo(GetGameSingle());
    if (G != None)
    {
        if (LastRevision == G.CheckRevision) return;
        LastRevision = G.CheckRevision;
        Cleared = G.WeekendMask();
        G.CampaignProgress(Done, Total);
        WeekLeft = Max(0, Total - Done);
        return;
    }
}

// Positions are in 800 x 600 map units. The glyphs follow the paper's -10 degree tilt.
function float Advance(string Letter)
{
    if (Letter == "I" || Letter == "'") return 17;
    if (Letter == " ") return 21;
    if (Letter == "W" || Letter == "M") return 42;
    return 35;
}

function WriteLine(Canvas C, float X, float Y, float Scale, float Row, string Label,
    bool bHeading, bool bCurrent, int CrossIndex)
{
    local int j, Glyph;
    local Texture Strike;
    local string Letter;
    local float Width, Size, PenX, LineX, LineY, CX, CY, Tile, Lift;

    Label = Caps(Label);
    for (j = 0; j < Len(Label); j++)
        Width += Advance(Mid(Label,j,1));
    if (Width <= 0) return;
    if (bHeading) Size = 0.49;
    else Size = FMin(0.404, 269.0 / Width);
    Width *= Size;
    PenX = -159 + 3*Sin(Row);
    if (bHeading) PenX = -Width*0.5;
    LineX = X + (526 + 0.985*PenX + 0.174*Row)*Scale;
    LineY = Y + (299 - 0.174*PenX + 0.985*Row)*Scale;

    C.SetDrawColor(29,40,80,255);
    if (bCurrent && CrossIndex < 0)
    {
        // A small pen mark in the margin keeps the active row easy to find.
        C.SetPos(LineX-20*Scale,LineY-5*Scale);
        C.DrawTile(Texture'APWeekendInk',15*Scale,15*Scale,384,64,64,64);
    }
    if (!bHeading) C.SetDrawColor(198,20,28,255);
    if (CrossIndex == -2) C.SetDrawColor(104,96,84,165);
    PenX = 0;
    for (j = 0; j < Len(Label); j++)
    {
        Letter = Mid(Label,j,1);
        Glyph = InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ'",Letter);
        PenX += 0.5*Advance(Letter)*Size;
        if (Glyph >= 0)
        {
            Lift = 0.66*Sin(j*2.4+Row);
            Tile = 64*Size*Scale*(1+0.035*Sin(j+Row));
            CX = LineX + 0.985*PenX*Scale;
            CY = LineY + (Lift - 0.174*PenX)*Scale;
            C.SetPos(CX-Tile*0.5,CY-Tile*0.5);
            C.DrawTile(Texture'APWeekendInk',Tile,Tile,(Glyph%8)*64,(Glyph/8)*64,64,64);
        }
        PenX += 0.5*Advance(Letter)*Size;
    }
    if (bHeading)
    {
        C.SetPos(X+(659+0.174*Row)*Scale,Y+(260+0.985*Row)*Scale);
        C.SetDrawColor(255,255,255,255);
        C.DrawTile(Texture'APLogo',27*Scale,27*Scale,0,0,Texture'APLogo'.USize,Texture'APLogo'.VSize);
        C.SetDrawColor(29,40,80,255);
        LineY += 14*Scale;
        Width = (Width+15)*Scale;
        C.SetPos(LineX-7*Scale,LineY-Width*0.18);
        C.DrawTile(Texture'APWeekendInk',Width,Width*0.20,192,192,320,64);
    }
    else if (CrossIndex >= 0 && CrossoutTex.Length > 0)
    {
        Strike = CrossoutTex[CrossIndex % CrossoutTex.Length];
        if (Strike == None) return;
        // Stock strokes have transparent margins around the actual scribble.
        C.SetDrawColor(146,128,128,182);
        Width *= Scale;
        C.SetPos(LineX-0.27*Width,LineY-0.275*Width);
        C.DrawTile(Strike,1.54*Width,0.38*Width,0,0,Strike.USize,Strike.VSize);
    }
}

// Keep the tally separate from the strike so a cleared chapter can still show loot.
function WriteCount(Canvas C, float X, float Y, float Scale, float Row, int Count)
{
    local int Digit;
    local float PenX;
    PenX = 158;
    C.SetDrawColor(255,255,255,255);
    do
    {
        Digit = Count % 10;
        C.SetPos(X+(517+0.985*PenX+0.174*Row)*Scale,
                 Y+(287-0.174*PenX+0.985*Row)*Scale);
        C.DrawTile(Texture'APMapInk',18*Scale,24*Scale,Digit*48,0,48,64);
        PenX -= 12;
        Count /= 10;
    } until (Count <= 0);
}

function RenderScreen(Canvas C)
{
    local int i, N, CrossIndex, Amount;
    local APGameInfo G;
    local float X, Y, W, H, Row, Scale;
    local byte OldStyle;
    local color OldColor;

    if (!bEnableRender || BackgroundTex == None) return;
    UpdateProgress();
    G = APGameInfo(GetGameSingle());
    OldStyle = C.Style;
    OldColor = C.DrawColor;
    W = FMin(C.ClipX, C.ClipY * 4 / 3);
    H = W * 0.75;
    Scale = W / 800;
    X = (C.ClipX - W) * 0.5;
    Y = (C.ClipY - H) * 0.5;
    C.Style = 1;
    C.SetDrawColor(255,255,255,255);
    C.SetPos(X,Y);
    C.DrawTile(BackgroundTex,W,H,0,0,BackgroundTex.USize,BackgroundTex.VSize);

    C.Style = 5;
    C.SetPos(X+286*Scale,Y+9*Scale);
    C.DrawTile(Texture'APWeekendPaper',480*Scale,580*Scale,0,0,512,512);
    Row = -217;
    N = class'APWeekend'.default.MissionCount;
    for (i = 0; i < N; i++)
    {
        if (i == 0)
        {
            WriteLine(C,X,Y,Scale,Row,"Saturday",true,false,-1);
            Row += 36;
        }
        else if (i == class'APWeekend'.default.SundayStart)
        {
            Row += 8;
            WriteLine(C,X,Y,Scale,Row,"Sunday",true,false,-1);
            Row += 36;
        }
        CrossIndex = -1;
        if ((Cleared & (1 << i)) != 0) CrossIndex = i;
        if (G != None)
        {
            if (!G.MissionOpen(i)) CrossIndex = -2;
            else
            {
                Amount = G.ChapterTokens(i);
                if (Amount >= 0) WriteCount(C,X,Y,Scale,Row,Amount);
            }
        }
        WriteLine(C,X,Y,Scale,Row,class'APWeekend'.default.Mission[i],
            false,i == CurrentChapter,CrossIndex);
        Row += 29;
    }
    bFancyMapFade = false;
    DrawWeekLeft(C,X,Y,W,H);
    C.DrawColor = OldColor;
    C.Style = OldStyle;
    if (!bLoggedPage)
    {
        Log("Weekend map: chapter=" $ CurrentChapter $ " left=" $ WeekLeft $ " rows=" $ i);
        bLoggedPage = true;
    }
}
