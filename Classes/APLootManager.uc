///////////////////////////////////////////////////////////////////////////////
// One per level in Lootsanity. Budget both conversion work and projected lights.
// Use the current map's catalog indexes only after CHECKEDEND. No travel data.
///////////////////////////////////////////////////////////////////////////////
class APLootManager extends Info;

var APGameInfo Game;
var array<Pickup> Pending;
var array<byte> Claimed;
var int Cursor, Missing;
var bool bBuilding, bReady;
var float EffectsWait, PingWait;
var Actor Best[6];
var float Score[6];
var APCheckGlow Lights[6];

function ResetBuild()
{
	bBuilding = false;
	Pending.Length = 0;
	Claimed.Length = 0;
	Cursor = 0;
	Missing = 0;
}

function StartBuild()
{
	local Pickup P;
	local APWorldPickup T;
	local array<Pickup> Far;
	local P2Player PC;
	local int i;

	if (bBuilding || !Game.bCheckedSyncReady)
		return;
	ResetBuild();
	if (Game.CatHereKey != Game.MapKey())
		Game.RebuildCatHere();
	Claimed.Length = Game.CatHere.Length;
	if (Claimed.Length == 0)
		return;
	PC = Game.GetPlayer();
	// Reserve already-spawned IDs before matching any nearby vanilla piles.
	foreach DynamicActors(class'APWorldPickup', T)
		if (!T.bDeleteMe && !T.bHidden)
			Pending[Pending.Length] = T;
	foreach AllActors(class'Pickup', P)
	{
		if (P.bDeleteMe || P.bHidden || APWorldPickup(P) != None
			|| APTimeWarpPickup(P) != None || APRestorePickup(P) != None
			|| Game.IsErrandWorldPickup(P) || P.DrawType == DT_None)
			continue;
		if (PC != None && PC.Pawn != None && VSize(P.Location - PC.Pawn.Location) <= 1200)
			Pending[Pending.Length] = P;
		else
			Far[Far.Length] = P;
	}
	for (i = 0; i < Far.Length; i++)
		Pending[Pending.Length] = Far[i];
	bBuilding = true;
}

function vector Spot(int Idx)
{
	local vector V;
	V.X = Game.CatX[Idx];
	V.Y = Game.CatY[Idx];
	V.Z = Game.CatZ[Idx];
	return V;
}

function MatchPickup(Pickup P)
{
	local int i, Idx, Slot;
	local float D, Limit;
	local string U, Cls;
	local APWorldPickup T;

	if (P == None || P.bDeleteMe || P.bHidden)
		return;
	if (APShopPickup(P) != None)
	{
		if (Game.UniqueForPickup(P) != "")
			Game.DressAPToken(P);
		return;
	}
	T = APWorldPickup(P);
	if (T != None)
	{
		for (i = 0; i < Claimed.Length; i++)
			if (Game.CatU[Game.CatHere[i]] ~= T.APUnique)
			{
				Claimed[i] = 1;
				if (Game.HasRecordedCheck(T.APUnique))
					Game.ConsumeAPToken(T);
				else if (Game.FindTokenSprite(T) == None)
					Game.DressAPToken(T);
				return;
			}
		return;
	}

	// A bank shelf can have dozens of same-class piles inside the radius.
	// Reserve exactly one slot per source, including collected locations.
	Cls = string(P.Class.Name);
	Limit = Game.CatalogMatchRadius();
	Slot = -1;
	for (i = 0; i < Claimed.Length; i++)
	{
		if (Claimed[i] != 0)
			continue;
		Idx = Game.CatHere[i];
		if (!(Game.CatCls[Idx] ~= Cls))
			continue;
		D = VSize(P.Location - Spot(Idx));
		if (D < Limit)
		{
			Slot = i;
			Limit = D;
		}
	}
	if (Slot < 0)
		return;
	U = Game.CatU[Game.CatHere[Slot]];
	Claimed[Slot] = 1;
	if (Game.HasRecordedCheck(U))
		return;
	T = Game.SpawnAPWorldAt(P.Location, U);
	if (T == None)
	{
		Claimed[Slot] = 0;
		return;
	}
	T.SourceName = P.Name;
	T.SourcePickup = P;
	T.Tag = P.Tag;
	P.SetCollision(false, false, false);
	P.bHidden = true;
	P.bAlwaysRelevant = false;
}

function BuildBatch()
{
	local int i, Idx;
	local string U;

	if (!Game.bCheckedSyncReady || !Game.IsMapTokenOpen()
		|| Game.CatHereKey != Game.MapKey() || Claimed.Length != Game.CatHere.Length)
	{
		ResetBuild();
		return;
	}
	for (i = 0; i < 8; i++)
	{
		if (Cursor < Pending.Length)
		{
			MatchPickup(Pending[Cursor]);
			Cursor++;
			continue;
		}
		// Recreate catalog locations without a surviving world pickup.
		while (Missing < Claimed.Length && Claimed[Missing] != 0)
			Missing++;
		if (Missing >= Claimed.Length)
		{
			bReady = true;
			ResetBuild();
			return;
		}
		Idx = Game.CatHere[Missing];
		Missing++;
		U = Game.CatU[Idx];
		if (Left(U, 3) == "SC_" && !Game.HasRecordedCheck(U))
			Game.SpawnAPWorldAt(Spot(Idx), U);
	}
}

// A candidate is either a logo sprite or an existing machine glow.
// Retain the previous winners a little longer to avoid flickering on turns.
function bool Selected(Actor A)
{
	local int i;
	for (i = 0; i < 6; i++)
		if (Best[i] == A)
			return true;
	return false;
}

function Consider(Actor A, vector Eye, vector Dir, bool bWasOn)
{
	local vector V;
	local float D, MinDot, MaxDist;
	local int i;

	V = A.Location - Eye;
	D = VSize(V);
	MinDot = 0.38;
	MaxDist = 5600;
	if (bWasOn)
	{
		MinDot = 0.18;
		MaxDist = 7000;
	}
	if (D > MaxDist || (D >= 80 && (V Dot Dir) < MinDot * D))
		return;
	if (bWasOn)
		D *= 0.9;
	if (D >= Score[5])
		return;
	i = 5;
	while (i > 0 && D < Score[i - 1])
	{
		Score[i] = Score[i - 1];
		Best[i] = Best[i - 1];
		i--;
	}
	Score[i] = D;
	Best[i] = A;
}

function UpdateEffects(float Elapsed)
{
	local P2Player PC;
	local APTokenSprite S, Nearest;
	local APCheckGlow G;
	local vector Eye, Dir;
	local int i;
	local float D, NearDist;
	local bool bGlow, bPing;

	PC = Game.GetPlayer();
	bGlow = Game.TokenGlowEnabled() && PC != None && PC.Pawn != None;
	bPing = Game.TokenBeepEnabled() && PC != None && PC.Pawn != None;
	if (bGlow || bPing)
	{
		Eye = PC.Pawn.Location;
		Eye.Z += PC.Pawn.BaseEyeHeight;
		Dir = vector(PC.GetViewRotation());
	}
	for (i = 0; i < 6; i++)
	{
		Best[i] = None;
		Score[i] = 999999;
	}
	NearDist = 3000;
	foreach DynamicActors(class'APTokenSprite', S)
	{
		if (S.Target == None || S.Target.bDeleteMe)
		{
			S.Destroy();
			continue;
		}
		if (S.Base != S.Target)
			S.AttachToPickup(S.Target);
		if (bGlow)
			Consider(S, Eye, Dir, S.bLit);
		if (PC != None && PC.Pawn != None)
		{
			D = VSize(S.Location - PC.Pawn.Location);
			Game.TryTokenPreview(S, PC.Pawn, D);
			if (bPing && D < NearDist)
			{
				Nearest = S;
				NearDist = D;
			}
		}
	}
	if (Nearest != None)
	{
		Nearest.PingWait = PingWait;
		Nearest.PingAtDistance(Elapsed, NearDist);
		PingWait = Nearest.PingWait;
	}
	if (bGlow)
		foreach DynamicActors(class'APCheckGlow', G)
			if (G.bMachine && G.Target != None && !G.Target.bDeleteMe)
				Consider(G, Eye, Dir, G.bSelected);

	// Turn off old projections first, including machine lights. Machines
	// keep their own heartbeat actors even when outside the light budget.
	foreach DynamicActors(class'APCheckGlow', G)
	{
		if (G.bMachine)
			G.bSelected = Selected(G);
		else
		{
			G.bSelected = false;
			for (i = 0; i < 6; i++)
				if (Lights[i] == G && APTokenSprite(Best[i]) != None
					&& G.Target == APTokenSprite(Best[i]).Target)
					G.bSelected = true;
		}
		if (!G.bSelected && G.bDynamicLight)
			G.ApplyLightMode();
	}
	foreach DynamicActors(class'APTokenSprite', S)
		S.bLit = Selected(S);
	for (i = 0; i < 6; i++)
	{
		S = APTokenSprite(Best[i]);
		if (S == None)
		{
			if (Lights[i] != None)
			{
				Lights[i].Destroy();
				Lights[i] = None;
			}
			G = APCheckGlow(Best[i]);
			if (G != None)
				G.ApplyLightMode();
			continue;
		}
		if (Lights[i] == None)
			Lights[i] = Spawn(class'APCheckGlow', self,, S.Location);
		G = Lights[i];
		if (G == None)
			continue;
		G.bSelected = true;
		if (G.Target != S.Target)
		{
			G.SetBase(None);
			G.AttachToPickup(S.Target);
		}
		G.SetGreyMode(S.Texture == Texture'Archipelago.APLogoGrey');
	}
	for (i = 0; i < 6; i++)
		Best[i] = None;
}

event Tick(float DeltaTime)
{
	if (Game == None || !Game.LootSanityEnabled())
	{
		Destroy();
		return;
	}
	if (bBuilding)
		BuildBatch();
	EffectsWait += DeltaTime;
	if (EffectsWait >= 0.20)
	{
		UpdateEffects(EffectsWait);
		EffectsWait = 0;
	}
}

// A pickup, GLOW 0, or map cleanup can destroy a light between scans.
// Clear its slot immediately, before the next UE2 garbage collection.
function ForgetLight(APCheckGlow Gone)
{
	local int i;

	for (i = 0; i < 6; i++)
		if (Lights[i] == Gone)
			Lights[i] = None;
}

function Destroyed()
{
	local int i;
	for (i = 0; i < 6; i++)
		if (Lights[i] != None)
			Lights[i].Destroy();
	Super.Destroyed();
}

defaultproperties
{
	bAlwaysTick=true
	RemoteRole=ROLE_None
}
