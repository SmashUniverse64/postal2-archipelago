///////////////////////////////////////////////////////////////////////////////
// Thrown TW-2003 clock radio. Pick it up while the shaft of light is
// visible to warp. When the light fades, the warp is canceled.
///////////////////////////////////////////////////////////////////////////////
class APTimeWarpPickup extends P2PowerupPickup;

#exec Texture Import File=Textures\APWarpRadioSkin.tga Name=APWarpRadioSkin Mips=On DXT=1
#exec NEW StaticMesh File=Models\APWarpRadio.ase Name=APWarpRadio

var int WarpDay;
var string WarpURL;
var string WarpLabel;
var bool bShowMap;
var bool bArmed;
var bool bReady;
var float GlowWait;
var APTimeWarpGlow Glow;
var APTimeWarpShaft Shaft;

const GLOW_DELAY = 2.5;
const GLOW_LIFE = 10.0;

function InitDroppedPickupFor(Inventory Inv)
{
	local APTimeWarpInv Warp;
	local rotator Facing;

	Super.InitDroppedPickupFor(Inv);
	Warp = APTimeWarpInv(Inv);
	if (Warp != None)
	{
		WarpDay = Warp.PendingDay;
		WarpURL = Warp.PendingURL;
		WarpLabel = Warp.PendingLabel;
		bShowMap = Warp.bPendingShowMap;
		bArmed = Warp.bArmed;
	}
	bOKToGrab = true;
	bReady = false;
	GlowWait = 0;
	bStasis = false;
	LightType = LT_None;
	bDynamicLight = false;
	bCorona = false;
	// The dial faces local -Y. Keep it upright and facing the thrower.
	if (Instigator != None)
	{
		Facing = Instigator.GetViewRotation();
		Facing.Pitch = 0;
		Facing.Roll = 0;
		Facing.Yaw -= 16384;
		SetRotation(Facing);
	}
	Enable('Tick');
}

function KillGlowActors()
{
	if (Glow != None)
	{
		Glow.Destroy();
		Glow = None;
	}
	if (Shaft != None)
	{
		Shaft.Destroy();
		Shaft = None;
	}
}

function StartTreeGlow()
{
	bReady = true;
	GlowWait = 0;
	if (Glow == None || Glow.bDeleteMe)
		Glow = Spawn(class'APTimeWarpGlow', self,, Location + vect(0,0,20));
	if (Glow != None)
		Glow.AttachToPickup(self);
	if (Shaft == None || Shaft.bDeleteMe)
		Shaft = Spawn(class'APTimeWarpShaft', self,, Location);
	if (Shaft != None)
		Shaft.AttachToPickup(self);
	if (P2GameInfoSingle(Level.Game) != None
		&& P2GameInfoSingle(Level.Game).GetPlayer() != None)
		P2GameInfoSingle(Level.Game).GetPlayer().ClientMessage(
			"Time Warp is ready. Pick it up to warp.");
}

function EndWarpGlow()
{
	bReady = false;
	bArmed = false;
	KillGlowActors();
	if (P2GameInfoSingle(Level.Game) != None
		&& P2GameInfoSingle(Level.Game).GetPlayer() != None)
		P2GameInfoSingle(Level.Game).GetPlayer().ClientMessage(
			"Time Warp faded. Pick it up.");
}

event Tick(float DeltaTime)
{
	Super.Tick(DeltaTime);
	if (!bArmed)
		return;
	if (!bReady)
	{
		GlowWait += DeltaTime;
		if (GlowWait >= GLOW_DELAY)
			StartTreeGlow();
		return;
	}
	GlowWait += DeltaTime;
	if (GlowWait >= GLOW_LIFE)
		EndWarpGlow();
}

simulated function Destroyed()
{
	KillGlowActors();
	Super.Destroyed();
}

state Pickup
{
Begin:
	SetTimer(0.1, false);
	Enable('Tick');
}

defaultproperties
{
	InventoryType=class'Archipelago.APTimeWarpInv'
	PickupMessage="You picked up Time Warp."
	DrawType=DT_StaticMesh
	StaticMesh=StaticMesh'Archipelago.APWarpRadio'
	Skins(0)=Texture'Archipelago.APWarpRadioSkin'
	DrawScale=1.2
	// Feet are 7.5 units below the origin. Keep the original grab cylinder.
	PrePivot=(Z=27.0)
	CollisionRadius=40
	CollisionHeight=36
	bAllowMovement=true
	bRecordAfterPickup=false
	bOKToGrab=true
	bAlwaysTick=true
	bStasis=false
	bUnlit=true
	AmbientGlow=255
}
