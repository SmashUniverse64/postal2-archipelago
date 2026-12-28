// First-person petition. The shader masks only the two printed lines on the
// stock paper. Project the replacement type from the animated clipboard bone.
class APPetition extends Object;

#exec Texture Import File=Textures\APPetitionInk.tga Name=APPetitionInk Mips=On ALPHA=1
#exec Texture Import File=Textures\APPetitionMask.tga Name=APPetitionMask Mips=Off ALPHA=1

var Shader Page;
var string LastText;
var int Advance[95]; // Tenths of a pixel at 48 px/em, Liberation Serif.
var string Lines[5];
var float Widths[5], Em;
var int Count;

// Dimensions in MESH_Clipboard local space. The width leaves a margin on
// both sides, and the height ends just above the first signature box.
const BodyWidth = 15.65;
const BodyHeight = 2.74;
const BodyCenter = -5.92;

function Material GetPaper(string Text)
{
    local Combiner MaskedPage;

    if (Page == None)
    {
        MaskedPage = new(self) class'Combiner';
        MaskedPage.Material1 = Texture'WeaponSkins.clipboard_timb';
        MaskedPage.Material2 = Texture'Archipelago.APPetitionMask';
        MaskedPage.Mask = MaskedPage.Material2;
        MaskedPage.CombineOperation = CO_AlphaBlend_With_Mask;
        MaskedPage.AlphaOperation = AO_Use_Alpha_From_Material1;
        Page = new(self) class'Shader';
        Page.Diffuse = MaskedPage;
    }
    if (LastText != Text)
    {
        LastText = Text;
        Layout(Text);
    }
    return Page;
}

function int Glyph(string S, int Index)
{
    local int Code;

    Code = Asc(Mid(S, Index, 1));
    if (Code < 32 || Code > 126)
        return 31; // question mark
    return Code - 32;
}

// Measure once per change. Prefer word boundaries, but allow a long AP slot
// or an unbroken item name to span lines instead of clipping the reward.
function bool Wrap(string S, float Size)
{
    local int i, BreakAt;
    local float Used, AtSpace, Step;

    Count = 0;
    while (Len(S) > 0)
    {
        if (Count >= ArrayCount(Lines) || (Count+1)*Size > BodyHeight)
            return false;
        Used = 0;
        BreakAt = -1;
        for (i = 0; i < Len(S); i++)
        {
            if (Mid(S, i, 1) == " ")
            {
                BreakAt = i;
                AtSpace = Used;
            }
            Step = Advance[Glyph(S, i)] * Size / 480.0;
            if (Used + Step > BodyWidth)
                break;
            Used += Step;
        }
        if (i < Len(S) && BreakAt > 0)
        {
            i = BreakAt;
            Used = AtSpace;
        }
        Lines[Count] = Left(S, i);
        Widths[Count] = Used;
        Count++;
        S = Mid(S, i);
        while (Left(S, 1) == " ")
            S = Mid(S, 1);
    }
    return true;
}

function Layout(string S)
{
    // The bridge caps text at 160 printable characters. Even 160 W's fit
    // at the last size. Keep the common one- and two-line requests large.
    for (Em = 1.34; Em >= 0.29; Em -= 0.025)
        if (Wrap(S, Em))
            return;
    Count = 0;
}

function PrintPage(Canvas C, ClipboardWeapon W)
{
    local coords Bone;
    local vector Cam, Forward, Right, Up, P, Start;
    local rotator View;
    local int i, j, Row;
    local float Focus, X, Y, Depth, Size, Cursor, HalfStep, Height;
    local float OldX, OldY, OldYL;
    local byte OldStyle;
    local color OldColor;

    if (Count == 0 || W.DisplayFOV <= 0 || W.DisplayFOV >= 175)
        return;
    Bone = W.GetBoneCoords('MESH_Clipboard');
    C.GetCameraLocation(Cam, View);
    GetAxes(View, Forward, Right, Up);
    Start = Bone.Origin - Cam;
    // The Dude turns the page away to collect a signature.
    if ((Start dot Bone.ZAxis) >= 0 || (Start dot Forward) < 3)
        return;
    Focus = C.SizeX * 0.5 / Tan(W.DisplayFOV * Pi / 360);
    OldStyle = C.Style;
    OldColor = C.DrawColor;
    OldX = C.CurX;
    OldY = C.CurY;
    OldYL = C.CurYL;
    C.SetDrawColor(255, 255, 255, 235);
    C.Style = 5; // STY_Alpha
    for (Row = 0; Row < Count; Row++)
    {
        Cursor = -Widths[Row] * 0.5;
        Height = BodyCenter + (Row - (Count-1)*0.5) * Em;
        for (i = 0; i < Len(Lines[Row]); i++)
        {
            j = Glyph(Lines[Row], i);
            HalfStep = Advance[j] * Em / 960.0;
            P = Start + Bone.XAxis * (Cursor+HalfStep) + Bone.YAxis * Height;
            Cursor += 2*HalfStep;
            Depth = P dot Forward;
            if (Depth <= 3 || j == 0)
                continue;
            X = C.SizeX*0.5 + Focus*(P dot Right)/Depth;
            Y = C.SizeY*0.5 - Focus*(P dot Up)/Depth;
            Size = Focus/Depth * Em * 1.28;
            if (X < -Size || X > C.SizeX+Size || Y < -Size || Y > C.SizeY+Size)
                continue;
            C.SetPos(X-Size*0.435, Y-Size*0.5);
            C.DrawTile(Texture'Archipelago.APPetitionInk', Size*0.87, Size,
                (j%16)*64, (j/16)*64, 64, 64);
        }
    }
    C.Style = OldStyle;
    C.DrawColor = OldColor;
    C.SetPos(OldX, OldY);
    C.CurYL = OldYL;
}

defaultproperties
{
    Advance(0)=120
    Advance(1)=160
    Advance(2)=196
    Advance(3)=240
    Advance(4)=240
    Advance(5)=400
    Advance(6)=373
    Advance(7)=86
    Advance(8)=160
    Advance(9)=160
    Advance(10)=240
    Advance(11)=271
    Advance(12)=120
    Advance(13)=160
    Advance(14)=120
    Advance(15)=133
    Advance(16)=240
    Advance(17)=240
    Advance(18)=240
    Advance(19)=240
    Advance(20)=240
    Advance(21)=240
    Advance(22)=240
    Advance(23)=240
    Advance(24)=240
    Advance(25)=240
    Advance(26)=133
    Advance(27)=133
    Advance(28)=271
    Advance(29)=271
    Advance(30)=271
    Advance(31)=213
    Advance(32)=442
    Advance(33)=347
    Advance(34)=320
    Advance(35)=320
    Advance(36)=347
    Advance(37)=293
    Advance(38)=267
    Advance(39)=347
    Advance(40)=347
    Advance(41)=160
    Advance(42)=187
    Advance(43)=347
    Advance(44)=293
    Advance(45)=427
    Advance(46)=347
    Advance(47)=347
    Advance(48)=267
    Advance(49)=347
    Advance(50)=320
    Advance(51)=267
    Advance(52)=293
    Advance(53)=347
    Advance(54)=347
    Advance(55)=453
    Advance(56)=347
    Advance(57)=347
    Advance(58)=293
    Advance(59)=160
    Advance(60)=133
    Advance(61)=160
    Advance(62)=225
    Advance(63)=240
    Advance(64)=160
    Advance(65)=213
    Advance(66)=240
    Advance(67)=213
    Advance(68)=240
    Advance(69)=213
    Advance(70)=160
    Advance(71)=240
    Advance(72)=240
    Advance(73)=133
    Advance(74)=133
    Advance(75)=240
    Advance(76)=133
    Advance(77)=373
    Advance(78)=240
    Advance(79)=240
    Advance(80)=240
    Advance(81)=240
    Advance(82)=160
    Advance(83)=187
    Advance(84)=133
    Advance(85)=240
    Advance(86)=240
    Advance(87)=347
    Advance(88)=240
    Advance(89)=240
    Advance(90)=213
    Advance(91)=230
    Advance(92)=96
    Advance(93)=230
    Advance(94)=260
}
