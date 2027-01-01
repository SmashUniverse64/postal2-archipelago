// Isolated AP game with simulated server grants and the real weekend catalog.
class APWeekendTest extends APGameInfo;

var int Batch;

function EnsureBridge() {}
function RequestCatchUp(optional float MinGap) {}
function bool IsWaitingForAPClient() { return false; }

event InitGame(out string Options, out string Error)
{
    Super.InitGame(Options, Error);
    MapScreenClassName = "Archipelago.APWeekendTestMap";
}

event PostTravel(P2Pawn PlayerPawn)
{
    local APGameState S;
    local int i;
    Super.PostTravel(PlayerPawn);
    S = APState();
    S.CampaignMode = 1;
    S.bAPCaughtUp = true;
    S.bLootSanity = true;
    S.bGotStartDay = true;
    S.bStartDayApplied = true;
    S.bClientGateDone = true;
    for (i=0; i<13; i++)
        if (i != 4 || InStr(Caps(Level.GetLocalURL()), "AWTEST=1") < 0)
            S.AddUnlock("MISSION:"$i);
    Log("AW post travel " $ MapKey() $ " day=" $ S.CurrentDay);
}

event Tick(float DeltaTime)
{
    Super.Tick(DeltaTime);
    if (Batch < 0 || APState() == None) return;
    if (!LoadBatch(Batch))
    {
        Batch = -1;
        bCheckedSyncReady = true;
        InvalidateMapTokCounts();
        bNeedStripCollected = true;
    }
    else Batch++;
}

// INSERT_CATALOG

defaultproperties
{
    PlayerControllerClassName="Archipelago.APWeekendTestPlayer"
}
