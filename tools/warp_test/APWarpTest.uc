// Offline regression for a save whose AP catch-up contains Home at 18/19.
// Only the test build uses this game type. Intercept travel and goal delivery.
class APWarpTest extends APGameInfo;

var int Frames, Travels, Goals;
var string Destination;

function EnsureBridge() {}
function RequestCatchUp(optional float MinGap) {}
function bool IsWaitingForAPClient() { return false; }
function bool CanPopupErrandMap() { return false; }
function TryShowApocalypseNews() { bApocalypseNewsPending = false; }
function ExpectOpen(string U)
{
	local int d,e;

	if (!FindErrand(U,d,e) || !Days[d].IsErrandActive(e) || Days[d].IsErrandComplete(e)
		|| HasRecordedCheck(U) || GameStateHasErrand(d,e))
		Log("WARPTEST FAIL expected open"@U);
}

function CheckRelease(APLink Mock)
{
	local int d,e;

	Mock.HandleLine("STARTER CashPaycheck");
	ForceErrandByName("CashPaycheck");
	if (AvailableErrands()!=0 || CountCampaignErrandsDone()!=1)
		Log("WARPTEST FAIL before released items");
	Mock.HandleLine("UNLOCK ERRAND:PayTicket");
	// Simulate a stale DayBase flag and a remote collection before and
	// after the five-item release, including an older client's full sync.
	FindErrand("PayTicket",d,e);
	Days[d].Errands[e].bCompleted=true;
	Mock.HandleLine("CHECKED GetGary|GetTree|Enter_POLICE");
	Mock.HandleLine("UNLOCK ERRAND:GivePresent");
	Mock.HandleLine("UNLOCK ERRAND:GetGary");
	Mock.HandleLine("UNLOCK ERRAND:GetTree");
	Mock.HandleLine("UNLOCK ERRAND:GetSteaks");
	Mock.HandleLine("UNLOCK ERRAND:GetAlternator");
	Mock.HandleLine("CHECKED GetGary|GetTree|GetSteaks|GetAlternator");
	Mock.HandleLine("CHECKEDEND");
	RefreshMapErrands();
	ExpectOpen("GetGary");
	ExpectOpen("GetTree");
	ExpectOpen("GetSteaks");
	ExpectOpen("GetAlternator");
	ExpectOpen("GivePresent");
	ExpectOpen("PayTicket");
	if (CountCampaignErrandsDone()!=1 || AvailableErrands()!=6 || !HasRecordedCheck("Enter_POLICE"))
		Log("WARPTEST FAIL shared checks");
	// A real saved completion missing its check must restore exactly once.
	FindErrand("GetTree",d,e);
	SaveCompletedErrand(d,e);
	RestoreSavedErrandChecks();
	RestoreSavedErrandChecks();
	if (!HasRecordedCheck("GetTree") || CountCampaignErrandsDone()!=2)
		Log("WARPTEST FAIL restoring saved errand");
	ForceErrandByName("GetGary");
	Mock.HandleLine("UNLOCK ERRAND:GetGary");
	RefreshMapErrands();
	if (!HasRecordedCheck("GetGary") || CountCampaignErrandsDone()!=3)
		Log("WARPTEST FAIL local errand after collection");
}

function SendGoal() { Goals++; }
function SendPlayerTo(PlayerController Player, string URL, optional bool bMaybePawnless)
{
	Travels++;
	Destination = URL;
}

function RestoreOtherErrands(APLink Mock)
{
	local int d,e;
	local string U;

	for (d=0;d<Days.Length;d++)
		for (e=0;e<Days[d].Errands.Length;e++)
		{
			U=Days[d].Errands[e].UniqueName;
			if (!(U ~= "GivePresent"))
				Mock.HandleLine("ERRANDDONE "$U);
		}
}

event Tick(float DeltaTime)
{
	local P2Player PC;
	local APLink Mock;
	local APTimeWarpInv Inv;
	local APTimeWarpPickup Drop;
	local string HomeURL;

	Super.Tick(DeltaTime);
	PC = GetPlayer();
	if (PC == None || PC.Pawn == None || APState() == None || IsCinematic())
		return;
	PC.bGodMode = true;
	Frames++;
	if (Frames != 35)
		return;

	APState().APSeed = "WarpTest";
	APState().bAPCaughtUp = true;
	APState().APStartDay = 4;
	APState().bWarpNapalm = true;
	Mock = Spawn(class'APLink');
	Mock.APGame = self;
	CheckRelease(Mock);
	Mock.HandleLine("CHECKED FridayHome|GivePresent");
	RestoreOtherErrands(Mock);
	Mock.HandleLine("CHECKEDEND");
	GiveTimeWarp(P2Pawn(PC.Pawn));
	if (CountCampaignErrandsDone() != 18 || !HasRecordedCheck("FridayHome") || !QueueDayWarp(4, 1))
		Log("WARPTEST FAIL before last errand");
	Inv = APTimeWarpInv(PC.Pawn.FindInventoryType(class'APTimeWarpInv'));
	HomeURL = Inv.PendingURL;
	Drop = Spawn(class'APTimeWarpPickup',,,PC.Pawn.Location + vect(0,0,160));
	if (Drop == None || HomeURL == "" || !Inv.bArmed)
		Log("WARPTEST FAIL preparing warp");
	Drop.bArmed = true;
	Drop.bReady = true;

	ForceErrandByName("GivePresent");
	if (!IsInState('RunningApocalypse') || !TheGameState.bIsApocalypse
		|| Inv.bArmed || Inv.bCanThrow || (Drop != None && !Drop.bDeleteMe))
		Log("WARPTEST FAIL breaking existing warps");
	if (QueueDayWarp(4, 1) || QueueStoryWarp(9))
		Log("WARPTEST FAIL accepting new warp");

	// Even a stale pickup callback before the map's riot starts must fail.
	TheGameState.bIsApocalypse = false;
	CommitTimeWarp(4, HomeURL, "Home", true);
	MaybeStartApocalypse(true);
	if (!TheGameState.bIsApocalypse || APState().TimeWarpUses != 0 || Travels != 0 || Goals != 0)
		Log("WARPTEST FAIL travel or reload");

	AtPlayerHouse(PC);
	AtPlayerHouse(PC);
	MaybeStartApocalypse();
	if (Goals != 1 || Travels != 1 || !(Destination ~= FinishedDayURL) || TheGameState.bIsApocalypse)
		Log("WARPTEST FAIL ending");
	Log("WARPTEST finished");
	ConsoleCommand("quit");
}
