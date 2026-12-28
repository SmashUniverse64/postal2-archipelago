///////////////////////////////////////////////////////////////////////////////
// Archipelago status and per-slot preferences.
///////////////////////////////////////////////////////////////////////////////
class APStatsScreen extends StatsScreen;

function Show(String URLin)
{
	URL = URLin;
	gamest = GetGameSingle().TheGameState;
	AfterFadeInScreen = 'HoldScreen';
	Super.Start();
}

function DrawToggle(Canvas C, float Width, float OffsetX, float RightX, out float Y,
	string Label, bool bOn)
{
	MyFont.DrawTextEx(C, Width, OffsetX + LEFT_START_X * Width, Y * C.ClipY,
		Label, 0, false, EJ_Left, YellowC);
	if (bOn)
		MyFont.DrawTextEx(C, Width, OffsetX + RightX * Width, Y * C.ClipY,
			"ON", 0, false, EJ_Left, GreenC);
	else
		MyFont.DrawTextEx(C, Width, OffsetX + RightX * Width, Y * C.ClipY,
			"OFF", 0, false, EJ_Left, PinkC);
	Y += INC_Y;
}

function bool OptionsReady(APGameInfo G)
{
	return G != None && G.APState() != None && G.Bridge != None
		&& G.Bridge.bClipboardReady && G.Bridge.IsConnected();
}

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
	local APGameInfo G;
	local string Option;
	local bool bEnable;

	if (!IsRunning() || IsEnding())
		return false;
	if (Key == IK_Escape)
	{
		if (Action == IST_Press)
			bPlayerWantsToEnd = true;
		return true;
	}
	if (Key == IK_1 || Key == IK_NumPad1)
		Option = "DEATHLINK";
	else if (Key == IK_2 || Key == IK_NumPad2)
		Option = "GLOW";
	else if (Key == IK_3 || Key == IK_NumPad3)
		Option = "BEEP";
	else
		return false;

	G = APGameInfo(GetGameSingle());
	if (Action != IST_Press || !OptionsReady(G))
		return true;
	if (Option == "DEATHLINK")
		bEnable = !G.DeathLinkEnabled();
	else if (Option == "GLOW")
		bEnable = !G.TokenGlowEnabled();
	else
		bEnable = !G.TokenBeepEnabled();

	// The clipboard pauses the game. Reflect the requested value immediately
	// while the client's OPTION reply waits for the network tick.
	G.Bridge.SendLine("SETOPTION "$Option$" "$int(bEnable));
	G.SetOption(Option, int(bEnable));
	return true;
}

function RenderScreen(canvas Canvas)
{
	local APGameInfo G;
	local float sxl, sxr, sy, NearestFourByThree, OffsetX;

	if (!bEnableRender)
		return;

	DrawBackground(Canvas);

	G = APGameInfo(GetGameSingle());
	if (G == None || MyFont == None)
		return;

	NearestFourByThree = GetPlayer().GetFourByThreeResolution(Canvas);
	OffsetX = (Canvas.ClipX - NearestFourByThree) / 2;
	sxl = LEFT_START_X;
	// Stock stats put the value at 0.7. Our values are sentences, so sit them closer.
	sxr = 0.42;
	sy = START_Y;

	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Slot", G.ClipboardTitle());
	sy += INC_Y * 0.5;
	if (OptionsReady(G))
		DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Options", "Press 1, 2 or 3 to toggle");
	else
		DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Options", "Connect the updated Postal 2 Client");
	DrawToggle(Canvas, NearestFourByThree, OffsetX, sxr, sy, "[1] Death Link", G.DeathLinkEnabled());
	DrawToggle(Canvas, NearestFourByThree, OffsetX, sxr, sy, "[2] Token Glow", G.TokenGlowEnabled());
	DrawToggle(Canvas, NearestFourByThree, OffsetX, sxr, sy, "[3] Token Heartbeat", G.TokenBeepEnabled());
	sy += INC_Y * 0.5;
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Today", G.ClipboardDay());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Today's list", G.ClipboardErrandsLeft());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Any day", G.ClipboardPetition());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Week", G.ClipboardWeek());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "In logic", G.ClipboardTracker());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Days open", G.ClipboardDaysOpen());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Hunt today", G.ClipboardHuntMaps());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Tokens here", G.ClipboardMapPickupsLeft());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Machines", G.ClipboardMapMachines());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Time Warps", G.ClipboardTimeWarps());
	DrawKV(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, "Time BK'd", G.ClipboardBKTime());
	DrawWeapons(Canvas, NearestFourByThree, OffsetX, sxl, sxr, sy, G.ClipboardWeapons());

	if (sy < 0.90)
	{
		sy += INC_Y;
		MyFont.DrawTextEx(Canvas, NearestFourByThree, OffsetX + (sxl * NearestFourByThree), sy * Canvas.ClipY,
			"Throw Time Warp to change days.", 0, false, EJ_Left);
	}
}

function DrawBackground(canvas Canvas)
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

function DrawRow(canvas Canvas, float Width, float OffsetX, float sxl, float sxr, float sy, string LeftText, string RightText)
{
	if (LeftText != "")
		MyFont.DrawTextEx(Canvas, Width, OffsetX + (sxl * Width), sy * Canvas.ClipY, LeftText, 0, false, EJ_Left);
	if (RightText != "")
		MyFont.DrawTextEx(Canvas, Width, OffsetX + (sxr * Width), sy * Canvas.ClipY, RightText, 0, false, EJ_Left);
}

function DrawKV(canvas Canvas, float Width, float OffsetX, float sxl, float sxr, out float sy, string LeftText, string RightText)
{
	local string Rest, Line;

	if (RightText == "")
		return;
	Rest = RightText;
	Line = ClipChop(Rest, 46);
	DrawRow(Canvas, Width, OffsetX, sxl, sxr, sy, LeftText, Line);
	sy += INC_Y;
	while (Rest != "")
	{
		Line = ClipChop(Rest, 46);
		DrawRow(Canvas, Width, OffsetX, sxl, sxr, sy, "", Line);
		sy += INC_Y;
	}
}

function DrawWeapons(canvas Canvas, float Width, float OffsetX, float sxl, float sxr, out float sy, string Weapons)
{
	local string Rest, Line;

	if (Weapons == "")
		return;
	// A short status stays on one row. The unlock list is drawn full width
	// so it does not wrap once per weapon under the right-hand column.
	if (InStr(Weapons, ",") == -1)
	{
		DrawKV(Canvas, Width, OffsetX, sxl, sxr, sy, "Weapons", Weapons);
		return;
	}
	DrawRow(Canvas, Width, OffsetX, sxl, sxr, sy, "Weapons", "");
	sy += INC_Y;
	Rest = Weapons;
	while (Rest != "")
	{
		Line = ClipChop(Rest, 62);
		DrawRow(Canvas, Width, OffsetX, sxl, sxr, sy, Line, "");
		sy += INC_Y;
	}
}

function string ClipChop(out string S, int MaxLen)
{
	local int i, Cut;
	local string Piece;

	if (S == "")
		return "";
	if (Len(S) <= MaxLen)
	{
		Piece = S;
		S = "";
		return Piece;
	}
	Cut = MaxLen;
	i = MaxLen;
	while (i > 8)
	{
		if (Mid(S, i, 1) == " " || Mid(S, i, 1) == ",")
		{
			if (Mid(S, i, 1) == ",")
				Cut = i + 1;
			else
				Cut = i;
			break;
		}
		i--;
	}
	Piece = Left(S, Cut);
	S = Mid(S, Cut);
	while (Left(S, 1) == " ")
		S = Mid(S, 1);
	return Piece;
}

defaultproperties
{
	bWantInputEvents=true
	Song="map_muzak.ogg"
	BackgroundName="P2Misc_full.InkyBlackness"
	TileName="nathans.Inventory.blackbox64"
}
