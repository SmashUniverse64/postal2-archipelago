// Developer game only. No AP client, real seed, travel, or remote checks.
class APDebugGame extends APGameInfo;

var bool bScan, bOverrideDay, bLoaded, bIndexed, bReveal, bNames, bCompass;
var bool bRebuild, bJump, bJumping;
var int Hunt, Today, FrameCount, ScanIndex, Selected, Collected;
var array<string> Hints;
var array<APWorldPickup> Piles;
var array<byte> Done, Flagged;
var string ScanTarget, Note, Requested;
var float NoteUntil;
var vector Entry;
var APDebugScreen Board;
var Pawn ArmedPawn;

event InitGame(out string Options, out string Error)
{
    local FPSPawn NPC;
    Super.InitGame(Options, Error);
    bScan = ParseOption(Options, "LootScan") == "1";
    // In this crowded map the engine can exhaust its startup loop budget
    // initializing NPCs before the player even spawns. Geometry probes only.
    if (bScan && class'APWeekend'.static.MapLeaf(Level.GetLocalURL()) == "LOWERPARADISE3")
        foreach AllActors(class'FPSPawn', NPC)
            if (!NPC.bPlayer) NPC.Destroy();
    bOverrideDay = true;
    Requested = ParseOption(Options, "Inspect");
    Selected = -1;
    bCompass = true;
    bReveal = true;
    bNames = true;
}

// Stepping on a level exit during a probe must not replace the current map.
function SendPlayerTo(PlayerController Player, string URL, optional bool bMaybePawnless) {}
function SendPlayerLevelTransition(PlayerController Player, string URL, bool bRealLevelExit) {}
function EnsureBridge() {}
function RequestCatchUp(optional float MinGap) {}
function bool IsWaitingForAPClient() { return false; }
function bool LootSanityEnabled() { return true; }
function bool IsDayUnlocked(int Day) { return true; }
function bool IsMapTokenOpen(optional string K)
{
    return bLoaded && CatU.Length > 0 && Super.IsMapTokenOpen(K);
}
function bool AllowTravelURL(string URL) { return false; }
function LoadMapLoot(string K) {}

function SendCheck(string U)
{
    local int i;
    if (Left(U,3) != "SC_" || (bScan && U != ScanTarget) || !CatalogHasUnique(U) || HasRecordedCheck(U))
        return;
    Super.SendCheck(U);
    if (!HasRecordedCheck(U))
        return;
    for (i=0; i<CatU.Length; i++)
        if (CatU[i] == U)
        {
            Done[i] = 1;
            Collected++;
            Log("LOOT|CHECK|"$U);
            return;
        }
}

function bool PickupQuery(Pawn Other, Pickup Item)
{
    local APWorldPickup T;
    T = APWorldPickup(Item);
    if (bJumping || !bLoaded || bRebuild || (bScan && (T == None || T.APUnique != ScanTarget)))
        return false;
    return Super.PickupQuery(Other,Item);
}

function AddPile(string U, string Cls, string Hint, int Mask, int X, int Y, int Z)
{
    local int i;
    if (bScan || !bOverrideDay)
    {
        if ((Mask & (1 << Today)) == 0 || (!bScan && Today != Hunt))
            return;
    }
    i = CatU.Length;
    AddScroungeCatalog(U, Cls, MapKey(), X, Y, Z);
    if (CatU.Length == i)
        return;
    Hints[i] = Hint;
    Done[i] = int(HasRecordedCheck(U));
    Collected += Done[i];
}

function StartLab()
{
    local APWorldPickup T;
    local Pickup P;
    local APGameState GS;
    bRebuild = false;
    bIndexed = false;
    bLoaded = false;
    bJump = false;
    Selected = -1;
    Collected = 0;
    foreach DynamicActors(class'APWorldPickup',T)
    {
        P = T.SourcePickup;
        if (P != None && !P.bDeleteMe)
        {
            P.bHidden = false;
            P.SetCollision(true,false,false);
        }
        T.Destroy();
    }
    ClearScroungeCatalog();
    Hints.Length = 0;
    Done.Length = 0;
    Flagged.Length = 0;
    Piles.Length = 0;
    GS = APState();
    if (GS != None)
    {
        GS.APSeed = "OFFLINE-LOOT-LAB";
        GS.bAPCaughtUp = true;
        GS.bLootSanity = true;
    }
    Today = TheGameState.CurrentDay;
    LoadMapLoot(MapKey());
    Piles.Length = CatU.Length;
    Flagged.Length = CatU.Length;
    Log("LOOT|BEGIN|"$MapKey()$"|"$Today$"|"$CatU.Length);
    RebuildCatHere();
    if (bOverrideDay)
        SetMapTokenDay(MapKey(),Today);
    else
        SetMapTokenDay(MapKey(),Hunt);
    bCheckedSyncReady = true;
    bLoaded = true;
    if (CatU.Length == 0)
    {
        bIndexed = true;
        NotifyLab("No hunt today. F6 then 6 to override.");
        return;
    }
    if (LootManager == None)
        LootManager = Spawn(class'APLootManager',self);
    LootManager.Game = self;
    LootManager.StartBuild();
}

function IndexPiles()
{
    local APWorldPickup T;
    local int i;
    foreach DynamicActors(class'APWorldPickup',T)
        if (!T.bDeleteMe && !T.bHidden)
            for (i=0; i<CatU.Length; i++)
                if (T.APUnique == CatU[i])
                {
                    Piles[i] = T;
                    if (T.APUnique ~= Requested)
                        Selected = i;
                    break;
                }
    bIndexed = true;
    if (!bScan && Requested != "")
    {
        if (Selected >= 0)
            bJump = true;
        else
            NotifyLab("Requested token missing: "$Requested);
        Requested = "";
    }
}

function bool Available(int i)
{
    return i >= 0 && i < Piles.Length && Done[i] == 0 && Piles[i] != None
        && !Piles[i].bDeleteMe && !Piles[i].bHidden;
}

function int Nearest()
{
    local int i, Best;
    local float Dist, Limit;
    local vector Here;
    Best = -1;
    if (!bIndexed || GetPlayer() == None || GetPlayer().Pawn == None)
        return -1;
    Here = GetPlayer().Pawn.Location;
    for (i=0; i<Piles.Length; i++)
        if (Available(i))
        {
            Dist = VSize(Piles[i].Location - Here);
            if (Best < 0 || Dist < Limit)
            {
                Best = i;
                Limit = Dist;
            }
        }
    return Best;
}

function int TargetIndex()
{
    if (Available(Selected))
        return Selected;
    if (bCompass)
        return Nearest();
    return -1;
}

function NextPile()
{
    local int i, j;
    if (!bIndexed)
        return;
    for (i=1; i<=Piles.Length; i++)
    {
        j = (Selected+i) % Piles.Length;
        if (Available(j))
        {
            Selected = j;
            bJump = true;
            return;
        }
    }
    NotifyLab("No uncollected tokens found.");
}

function FlagTarget()
{
    local int i;
    i = TargetIndex();
    if (i < 0)
    {
        NotifyLab("Select a token with F7 or enable Nearest.");
        return;
    }
    if (Flagged[i] != 0)
    {
        NotifyLab("Already flagged  "$Hints[i]);
        return;
    }
    Flagged[i] = 1;
    Log("LOOT|FLAG|"$CatU[i]$"|"$Piles[i].Location$"|"$Today);
    NotifyLab("Flagged  "$Hints[i]);
}

function NotifyLab(string S)
{
    Note = S;
    NoteUntil = Level.TimeSeconds + 5;
}

// Sweep the standing pawn's footprint down to a walkable surface. Keep the
// cylinder clear of shelves and check visibility through the final gap.
function bool StandAt(Pawn Dude, vector Center, vector Offset, float RangeZ, out vector Spot)
{
    local vector A, B, H, N, Ext;
    Ext.X = Dude.CollisionRadius;
    Ext.Y = Ext.X;
    Ext.Z = 2;
    A = Center + Offset;
    A.Z += RangeZ;
    B = A;
    B.Z -= 2*RangeZ + Dude.CollisionHeight;
    // RangeZ limits the pawn's center. Starting the floor sweep that high
    // can find the story above a low ceiling (e.g. the Weed Room).
    if (bScan)
        A.Z -= Dude.CollisionHeight - Ext.Z;
    if (Trace(H,N,B,A,false,Ext) == None || N.Z < 0.7)
        return false;
    A = H + vect(0,0,2);
    Spot = H;
    Spot.Z += Dude.CollisionHeight;
    B = Spot;
    B.Z += Dude.CollisionHeight - 2;
    if (Trace(H,N,B,A,false,Ext) != None)
        return false;
    return true;
}

function JumpNear()
{
    local int i, j;
    local vector Offset, Spot, Goal, Eye;
    local rotator R;
    local P2Player PC;
    bJump = false;
    if (!Available(Selected))
        return;
    PC = GetPlayer();
    Goal = Piles[Selected].Location;
    for (i=0; i<3; i++)
        for (j=0; j<16; j++)
        {
            R.Yaw = j*4096;
            Offset = vector(R)*(144+i*80);
            if (!StandAt(PC.Pawn,Goal,Offset,160,Spot))
                continue;
            Eye = Spot;
            Eye.Z += PC.Pawn.BaseEyeHeight;
            if (!FastTrace(Goal,Eye))
                continue;
            bJumping = true;
            if (PC.Pawn.SetLocation(Spot))
            {
                PC.Pawn.Velocity = vect(0,0,0);
                PC.SetRotation(rotator(Goal-Eye));
                bJumping = false;
                NotifyLab("Inspect  "$Hints[Selected]);
                return;
            }
            bJumping = false;
        }
    NotifyLab("No clear landing. Follow the selected marker.");
}

function ShowClipboard(P2Player Player)
{
    if (bScan || Player == None || Player.Player == None || Player.Pawn == None
        || Player.CurrentScreen != None || IsCinematic())
        return;
    if (Board == None)
        Board = APDebugScreen(Player.Player.InteractionMaster.AddInteraction("Archipelago.APDebugScreen",Player.Player));
    if (Board == None || Board.IsRunning())
        return;
    Board.Show("");
    Player.CurrentScreen = Board;
    Player.SetMyOldState();
    Player.GotoState('WaitScreen');
}

// Give the manual tester a weapon without claiming an AP item or a map pickup.
function EquipDebugPistol(P2Player PC)
{
    local P2Pawn Dude;
    local PistolWeapon Pistol;

    Dude = P2Pawn(PC.Pawn);
    if (Dude == None)
        return;
    Pistol = PistolWeapon(Dude.CreateInventoryByClass(class'PistolWeapon'));
    if (Pistol == None || Pistol.AmmoType == None)
        return;
    Pistol.AmmoType.AddAmmo(Pistol.AmmoType.MaxAmmo);
    PC.ClientSetWeapon(Pistol.Class);
    ArmedPawn = Dude;
}

event Tick(float DeltaTime)
{
    local P2Player PC;
    Super.Tick(DeltaTime);
    FrameCount++;
    PC = GetPlayer();
    // The Brewery wake-up sequence temporarily unpossesses the player.
    // A frame limit expires too early on machines with uncapped rendering.
    if (bScan && Level.TimeSeconds > 75)
    {
        Log("LOOT|ABORT|timeout");
        ConsoleCommand("quit");
        return;
    }
    if (TheGameState == None || PC == None || FrameCount < 20)
        return;
    PC.bGodMode = true;
    if (PC.Pawn == None || PC.Pawn.Health <= 0 || IsCinematic())
        return;
    if (!bScan && PC.Pawn != ArmedPawn)
        EquipDebugPistol(PC);
    if (bRebuild && Board != None && Board.IsRunning())
        return;
    if (!bLoaded || bRebuild)
    {
        Entry = PC.Pawn.Location;
        Log("LOOT|ENTRY|"$Entry$"|"$PC.Pawn.CollisionRadius$"|"$PC.Pawn.CollisionHeight);
        StartLab();
        return;
    }
    if (!bIndexed && LootManager != None && LootManager.bReady)
        IndexPiles();
    if (!bIndexed)
        return;
    if (!bScan)
    {
        if (bJump && (Board == None || !Board.IsRunning()))
            JumpNear();
        return;
    }
    if (ScanIndex < CatU.Length)
    {
        Probe(PC,ScanIndex);
        ScanIndex++;
    }
    else
    {
        Log("LOOT|END|"$MapKey()$"|"$ScanIndex$"|"$Collected);
        ConsoleCommand("quit");
    }
}

function Result(int i, string Status, string Reason, string Route, vector Spot, vector Goal)
{
    Log("LOOT|RESULT|"$CatU[i]$"|"$Status$"|"$Reason$"|"$Route$"|"$Spot$"|"$Goal);
}

function Probe(P2Player PC, int i)
{
    local APWorldPickup T;
    local Pawn Dude;
    local int j;
    local float R, Height;
    local vector Goal, Spot, Offset, Actual;
    local rotator Turn;
    local string Route;
    local bool bFit, bTouch, bOrigin;

    Dude = PC.Pawn;
    if (!Available(i))
    {
        Result(i,"FAILED","Missing token","none",Spot,Goal);
        return;
    }
    T = Piles[i];
    Goal = T.Location;
    R = Dude.CollisionRadius + T.CollisionRadius;
    Height = Dude.CollisionHeight + T.CollisionHeight;
    for (j=0; j<25; j++)
    {
        if (j>0)
        {
            Turn.Yaw = (j-1)*4096;
            if (j<=16)
                Offset = vector(Turn)*(R-4);
            else
            {
                Turn.Yaw = (j-17)*8192;
                Offset = vector(Turn)*(R*0.5);
            }
        }
        if (!StandAt(Dude,Goal,Offset,Height,Spot) || Abs(Spot.Z-Goal.Z)>=Height)
            continue;
        bFit = true;
        if (!FastTrace(Goal,Spot))
            continue;
        bOrigin = VSize(Dude.Location-Entry)<12 || Dude.SetLocation(Entry);
        Route = "unverified";
        if (bOrigin && VSize(Dude.Location-Entry)<12)
        {
            if (PC.PointReachable(Spot))
                Route = "direct";
            else if (PC.FindPathTo(Spot,true) != None)
                Route = "path";
        }
        // Only the target may be consumed. UE2 dispatches Touch during
        // SetLocation. Retry for a pawn that was already touching this pile.
        ScanTarget = CatU[i];
        if (Dude.SetLocation(Spot))
        {
            Actual = Dude.Location - Goal;
            if (Abs(Actual.Z)<Height && VSize(Actual*vect(1,1,0))<R)
            {
                bTouch = true;
                if (!HasRecordedCheck(ScanTarget) && T != None && !T.bDeleteMe)
                    T.Touch(Dude);
            }
        }
        ScanTarget = "";
        if (HasRecordedCheck(CatU[i]))
        {
            if (Route == "unverified" || VSize(Dude.Location-Spot)>12)
                Result(i,"REVIEW","Collected but route uncertain",Route,Dude.Location,Goal);
            else
                Result(i,"PASS","Local check recorded",Route,Dude.Location,Goal);
            return;
        }
    }
    if (bTouch)
        Result(i,"FAILED","Overlap did not record a check",Route,Spot,Goal);
    else if (bFit)
        Result(i,"REVIEW","Obstructed or rejected landing","none",Spot,Goal);
    else
        Result(i,"REVIEW","No standing position found","none",Spot,Goal);
}

defaultproperties
{
    GameName="Offline Loot Lab"
    HUDType="Archipelago.APDebugHUD"
    PlayerControllerClassName="Archipelago.APDebugPlayer"
}
