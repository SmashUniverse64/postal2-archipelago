///////////////////////////////////////////////////////////////////////////////
// Day-select screen for Time Warp. 1-5 pick a day, then Home or an unlocked
// warp point. 6-9 and 0 story maps. Esc cancels (or goes back from the dest page).
///////////////////////////////////////////////////////////////////////////////
class APTimeWarpScreen extends StatsScreen;

var int MenuPage;
var int PendingDay;

function Show(String URLin)
{
	URL = "";
	MenuPage = 0;
	PendingDay = 0;
	AfterFadeInScreen = 'HoldScreen';
	bWantInputEvents = true;
	Super.Start();
}

function RenderScreen(canvas Canvas)
{
	if (!bEnableRender)
		return;
	DrawWarpBackground(Canvas);
	if (MenuPage >= 2)
        RenderChapterPage(Canvas);
    else if (MenuPage == 1)
        RenderDestPage(Canvas);
	else
		RenderDayPage(Canvas);
}

function RenderDayPage(canvas Canvas)
{
	local APGameInfo G;
	local float sxl, sy, NearestFourByThree, OffsetX;
	local int d;
	local string Line;

	G = APGameInfo(GetGameSingle());
	if (G == None || MyFont == None)
		return;

	NearestFourByThree = GetPlayer().GetFourByThreeResolution(Canvas);
	OffsetX = (Canvas.ClipX - NearestFourByThree) / 2;
	sxl = LEFT_START_X;
	sy = START_Y;

	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"TIME WARP", 1, false, EJ_Left);
	sy += INC_Y * 1.5;

	for (d = 0; d < 5 && !G.WeekendOnlyGame(); d++)
	{
		Line = G.TimeWarpDayLine(d);
		MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
			Line, 0, false, EJ_Left);
		sy += INC_Y;
		Line = G.TimeWarpErrandLine(d);
		if (Line != "")
		{
			MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
				"    "$Line, 0, false, EJ_Left);
			sy += INC_Y;
		}
		sy += INC_Y * 0.3;
	}

	if (!G.WeekendOnlyGame()) Line = G.TimeWarpPetitionLine();
	if (Line != "")
	{
		sy += INC_Y * 0.4;
		MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
			"ANY DAY", 0, false, EJ_Left);
		sy += INC_Y;
		MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
			"    "$Line, 0, false, EJ_Left);
	}

	sy += INC_Y * 0.5;
    if (G.WeekendGame())
    {
        Line = "6  Saturday     7  Sunday";
        if (!G.WeekendOnlyGame()) Line = Line $ "     8  Story maps";
        MyFont.DrawTextEx(Canvas,NearestFourByThree,OffsetX+sxl*NearestFourByThree,sy*Canvas.ClipY,
            Line,0,false,EJ_Left);
        return;
    }
	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"STORY MAPS", 0, false, EJ_Left);
	sy += INC_Y;
	for (d = 6; d <= 9; d++)
	{
		Line = G.TimeWarpStoryLine(d);
		if (Line != "")
		{
			MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
				Line, 0, false, EJ_Left);
			sy += INC_Y;
		}
	}
	Line = G.TimeWarpStoryLine(0);
	if (Line != "")
	{
		MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
			Line, 0, false, EJ_Left);
		sy += INC_Y;
	}

	sy += INC_Y * 0.4;
	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"1-5 pick a day, then a warp point. 6-9 and 0 story maps. Esc cancels.", 0, false, EJ_Left);
}

function RenderChapterPage(Canvas C)
{
    local APGameInfo G;
    local int i, First, Last, Slot, N;
    local string Line;
    local float W, X, Y;

    G = APGameInfo(GetGameSingle());
    if (G == None || MyFont == None) return;
    W = GetPlayer().GetFourByThreeResolution(C);
    X = (C.ClipX - W)*0.5 + LEFT_START_X*W;
    Y = START_Y;
    if (MenuPage == 2) { Line="SATURDAY"; Last=5; }
    else if (MenuPage == 3) { Line="SUNDAY"; First=5; Last=13; }
    else { Line="STORY MAPS"; First=6; Last=11; }
    MyFont.DrawTextEx(C,W,X,Y*C.ClipY,Line,1,false,EJ_Left);
    for (i=First; i<Last; i++)
    {
        if (MenuPage == 4) Line = G.TimeWarpStoryLine(i%10);
        else
        {
            Slot = i-First+1;
            Line = string(Slot)$"  "$class'APWeekend'.default.Mission[i];
            if (!G.MissionOpen(i)) Line = Line $ "  LOCKED";
            else
            {
                if (G.HasRecordedCheck(class'APWeekend'.static.CheckKey(i))) Line = Line $ "  done";
                N = G.ChapterTokens(i);
                if (N >= 0) Line = Line $ "  (" $ N $ " left)";
            }
        }
        Y += INC_Y*1.4;
        MyFont.DrawTextEx(C,W,X,Y*C.ClipY,Line,0,false,EJ_Left);
    }
    MyFont.DrawTextEx(C,W,X,(Y+2*INC_Y)*C.ClipY,"Esc to go back",0,false,EJ_Left);
}

function RenderDestPage(canvas Canvas)
{
	local APGameInfo G;
	local float sxl, sy, NearestFourByThree, OffsetX;
	local int Slot, n;
	local string Line, DayName;

	G = APGameInfo(GetGameSingle());
	if (G == None || MyFont == None)
		return;

	NearestFourByThree = GetPlayer().GetFourByThreeResolution(Canvas);
	OffsetX = (Canvas.ClipX - NearestFourByThree) / 2;
	sxl = LEFT_START_X;
	sy = START_Y;

	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"TIME WARP", 1, false, EJ_Left);
	sy += INC_Y * 1.5;

	DayName = "";
	if (G.Days.Length > PendingDay && G.Days[PendingDay] != None)
		DayName = G.Days[PendingDay].Description;
	if (DayName == "")
		DayName = string(PendingDay + 1);
	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		DayName, 0, false, EJ_Left);
	sy += INC_Y * 1.2;

	n = G.TimeWarpDestCount(PendingDay);
	for (Slot = 1; Slot <= n; Slot++)
	{
		Line = G.TimeWarpDestLine(PendingDay, Slot);
		if (Line != "")
		{
			MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
				Line, 0, false, EJ_Left);
			sy += INC_Y;
		}
	}

	sy += INC_Y * 0.8;
	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"Throw Time Warp after you pick. Pick it up when it lights.", 0, false, EJ_Left);
	sy += INC_Y;
	MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
		"Esc back.", 0, false, EJ_Left);
}

function DrawWarpBackground(canvas Canvas)
{
	local float NearestFourByThree, OffsetX;

	if (BackgroundTex == None)
		return;
	if (bStretch)
	{
		Canvas.Style = 1;
		Canvas.SetDrawColor(255, 255, 255);
		Canvas.SetPos(0, 0);
		Canvas.DrawTile(BackgroundTex, Canvas.SizeX, Canvas.SizeY, 0, 0, BackgroundTex.USize, BackgroundTex.VSize);
	}
	else
	{
		NearestFourByThree = FOUR_BY_THREE_ASPECT_RATIO * (Canvas.SizeY * 1);
		OffsetX = (Canvas.ClipX - NearestFourByThree) / 2;
		Canvas.Style = 1;
		Canvas.SetDrawColor(255, 255, 255);
		Canvas.SetPos(OffsetX, 0);
		Canvas.DrawTile(BackgroundTex, NearestFourByThree, Canvas.SizeY, 0, 0, BackgroundTex.USize, BackgroundTex.VSize);
	}
}

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
	local APGameInfo G;
    local int Index;
    if (Action != IST_Press) return false;
    G = APGameInfo(GetGameSingle());
    if (G == None) return false;
    if (MenuPage >= 2)
    {
        if (Key == IK_Escape) { MenuPage=0; return true; }
        if (Key == IK_0 || Key == IK_NumPad0) Index = 0;
        else if (Key == IK_1 || Key == IK_NumPad1) Index = 1;
        else if (Key == IK_2 || Key == IK_NumPad2) Index = 2;
        else if (Key == IK_3 || Key == IK_NumPad3) Index = 3;
        else if (Key == IK_4 || Key == IK_NumPad4) Index = 4;
        else if (Key == IK_5 || Key == IK_NumPad5) Index = 5;
        else if (Key == IK_6 || Key == IK_NumPad6) Index = 6;
        else if (Key == IK_7 || Key == IK_NumPad7) Index = 7;
        else if (Key == IK_8 || Key == IK_NumPad8) Index = 8;
        else if (Key == IK_9 || Key == IK_NumPad9) Index = 9;
        else return false;
        if (MenuPage == 4)
        {
            if (Index == 0 || Index >= 6) return TryWarpStory(Index);
            return true;
        }
        if (Index < 1 || Index > 8 || (MenuPage == 2 && Index > 5)) return true;
        if (MenuPage == 3) Index += 5;
        if (G.QueueMission(Index-1)) bPlayerWantsToEnd = true;
        return true;
    }
    if (MenuPage == 0 && G.WeekendGame())
    {
        if (Key == IK_6 || Key == IK_NumPad6) { MenuPage=2; return true; }
        if (Key == IK_7 || Key == IK_NumPad7) { MenuPage=3; return true; }
        if (!G.WeekendOnlyGame() && (Key == IK_8 || Key == IK_NumPad8)) { MenuPage=4; return true; }
        if (Key == IK_8 || Key == IK_NumPad8 || Key == IK_9 || Key == IK_NumPad9
            || Key == IK_0 || Key == IK_NumPad0) return true;
    }
	if (MenuPage == 1)
	{
		if (Key == IK_Escape)
		{
			MenuPage = 0;
			return true;
		}
		if (Key == IK_1 || Key == IK_NumPad1)
			return ConfirmDest(1);
		if (Key == IK_2 || Key == IK_NumPad2)
			return ConfirmDest(2);
		if (Key == IK_3 || Key == IK_NumPad3)
			return ConfirmDest(3);
		if (Key == IK_4 || Key == IK_NumPad4)
			return ConfirmDest(4);
		if (Key == IK_5 || Key == IK_NumPad5)
			return ConfirmDest(5);
		if (Key == IK_6 || Key == IK_NumPad6)
			return ConfirmDest(6);
		if (Key == IK_7 || Key == IK_NumPad7)
			return ConfirmDest(7);
		if (Key == IK_8 || Key == IK_NumPad8)
			return ConfirmDest(8);
		if (Key == IK_9 || Key == IK_NumPad9)
			return ConfirmDest(9);
		return false;
	}
	if (Key == IK_Escape)
	{
		bPlayerWantsToEnd = true;
		return true;
	}
	if (Key == IK_1 || Key == IK_NumPad1)
		return TryWarpDay(0);
	if (Key == IK_2 || Key == IK_NumPad2)
		return TryWarpDay(1);
	if (Key == IK_3 || Key == IK_NumPad3)
		return TryWarpDay(2);
	if (Key == IK_4 || Key == IK_NumPad4)
		return TryWarpDay(3);
	if (Key == IK_5 || Key == IK_NumPad5)
		return TryWarpDay(4);
	if (Key == IK_6 || Key == IK_NumPad6)
		return TryWarpStory(6);
	if (Key == IK_7 || Key == IK_NumPad7)
		return TryWarpStory(7);
	if (Key == IK_8 || Key == IK_NumPad8)
		return TryWarpStory(8);
	if (Key == IK_9 || Key == IK_NumPad9)
		return TryWarpStory(9);
	if (Key == IK_0 || Key == IK_NumPad0)
		return TryWarpStory(0);
	return false;
}

function bool TryWarpDay(int Day)
{
	local APGameInfo G;

	G = APGameInfo(GetGameSingle());
	if (G == None)
		return true;
	if (!G.IsDayUnlocked(Day))
		return true;
	PendingDay = Day;
	MenuPage = 1;
	return true;
}

function bool ConfirmDest(int Slot)
{
	local APGameInfo G;

	G = APGameInfo(GetGameSingle());
	if (G == None)
		return true;
	if (G.QueueDayWarp(PendingDay, Slot))
		bPlayerWantsToEnd = true;
	return true;
}

function bool TryWarpStory(int Slot)
{
	local APGameInfo G;

	G = APGameInfo(GetGameSingle());
	if (G != None && G.QueueStoryWarp(Slot))
		bPlayerWantsToEnd = true;
	return true;
}

defaultproperties
{
	Message=""
	bWantInputEvents=true
}
