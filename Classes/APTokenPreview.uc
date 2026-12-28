///////////////////////////////////////////////////////////////////////////////
// Visual only. Never spawn inventory or a second collectible. Reuse the
// actors and their own materials, even with hundreds of checks on a map.
///////////////////////////////////////////////////////////////////////////////
class APTokenPreview extends Actor;

#exec OBJ LOAD FILE=Timb_mesh.usx
#exec OBJ LOAD FILE=Zo_Highland_Meshes.usx
#exec Texture Import File=Textures\APWarpPinSkin.tga Name=APWarpPinSkin Mips=On DXT=1
#exec NEW StaticMesh File=Models\APWarpPin.ase Name=APWarpPin
#exec Texture Import File=Textures\APTokenColor.tga Name=APTokenColor Mips=Off DXT=1
#exec Texture Import File=Textures\APTokenGrey.tga Name=APTokenGrey Mips=Off DXT=1
#exec NEW StaticMesh File=Models\APTokenMark.ase Name=APTokenMark

var APTokenSprite Logo;
var APPreviewFade LogoFade;
var Shader MeshFade[8];
var ConstantColor Opacity;
var Combiner TrapSkin;
var Material BaseSkins[8];
var float Blend, YawAngle;
var int Tilt, BankAngle;

var float StartDistance;
const FullDistance = 135;
const TrapBrightness = 230; // 90% of the normal magazine brightness.

// Resolve only known grants to pickup models.
static function APGameInfo.PreviewModel ModelFor(string Grant)
{
	local APGameInfo.PreviewModel Item;

	switch (Caps(Grant))
	{
		case "APTOKEN": Item.Model = StaticMesh'Archipelago.APTokenMark'; break;
		case "WARP": Item.Model = StaticMesh'Archipelago.APWarpPin'; break;
		case "ERRAND:CASHPAYCHECK": Item.Model = StaticMesh'Timb_mesh.bank.money_bag'; break;
		case "ERRAND:VISITPRIEST": Item.Model = StaticMesh'Timb_mesh.signs.confessional_sign1'; break;
		case "ERRAND:VISITDAD": Item.Model = StaticMesh'Zo_Highland_Meshes.Cemetary.zo_dad_headstone'; break;
		case "ERRAND:VOTE": Item.Model = StaticMesh'Timb_mesh.vote.votingbooth_dawn'; break;
		default:
			if (Grant ~= "TRAP")
			{
				Item.bTrap = true;
				Grant = "OWNEDAMMO";
			}
			Item.Kind = PickupFor(Grant);
			if (Item.Kind != None)
				Item.Model = Item.Kind.default.StaticMesh;
	}
	return Item;
}

static function class<Pickup> PickupFor(string Grant)
{
	switch (Caps(Grant))
	{
		case "ERRAND:GETPAYCHECK": return class'Inventory.PaycheckPickup';
		case "ERRAND:GETMILK": return class'Inventory.MilkPickup';
		case "ERRAND:GETSIGNATURES": return class'Inventory.ClipboardPickup';
		case "ERRAND:RETURNBOOK": return class'Inventory.LibraryBookPickup';
		case "ERRAND:GETGARY": return class'Inventory.GaryBookPickup';
		case "ERRAND:GETTREE": return class'Inventory.TreePickup';
		case "ERRAND:GETNAPALM": return class'Inventory.NapalmPickupErrand';
		case "ERRAND:GETKROTCHY": return class'Inventory.KrotchyPickup';
		case "ERRAND:GETSTEAKS": return class'Inventory.SteakPickup';
		case "ERRAND:PAYTICKET": return class'Inventory.CitationPickup';
		case "ERRAND:GETALTERNATOR": return class'Inventory.AlternatorPickup';
		case "ERRAND:PICKUPPACKAGE": return class'Inventory.ParcelPickup';
		case "ERRAND:GIVEPRESENT": return class'Inventory.GiftPickup';
		case "ERRAND:VISITCLINIC": return class'Inventory.PillsPickup';
		// Spare Ammo represents any eligible weapon. Only the preview uses this magazine.
		case "OWNEDAMMO": return class'Inventory.MachinegunAmmoPickup';
		case "AWINVENTORY.MACHETEWEAPON": return class'AWInventory.MacheteWeapon'.default.PickupClass;
		case "AWINVENTORY.SCYTHEWEAPON": return class'AWInventory.ScytheWeapon'.default.PickupClass;
		case "AWINVENTORY.SLEDGEWEAPON": return class'AWInventory.SledgeWeapon'.default.PickupClass;
		case "AWPSTUFF.BASEBALLBATWEAPON": return class'AWPStuff.BaseballBatWeapon'.default.PickupClass;
		case "AWPSTUFF.CATLAUNCHERWEAPON": return class'AWPStuff.CatLauncherWeapon'.default.PickupClass;
		case "AWPSTUFF.CHAINSAWWEAPON": return class'AWPStuff.ChainsawWeapon'.default.PickupClass;
		case "AWPSTUFF.DUSTERSWEAPON": return class'AWPStuff.DustersWeapon'.default.PickupClass;
		case "AWPSTUFF.FLAMEWEAPON": return class'AWPStuff.FlameWeapon'.default.PickupClass;
		case "AWPSTUFF.NUKEWEAPON": return class'AWPStuff.NukeWeapon'.default.PickupClass;
		case "AWPSTUFF.SAWNOFFWEAPON": return class'AWPStuff.SawnOffWeapon'.default.PickupClass;
		case "ARCHIPELAGO.APHINTFLAREINV": return class'Archipelago.APHintFlareInv'.default.PickupClass;
		case "ARCHIPELAGO.APREPAIRINV": return class'Archipelago.APRepairInv'.default.PickupClass;
		case "ARCHIPELAGO.APWATERBOTTLEINV": return class'Archipelago.APWaterBottleInv'.default.PickupClass;
		case "EDSTUFF.BALIWEAPON": return class'EDStuff.BaliWeapon'.default.PickupClass;
		case "EDSTUFF.BETASHOTGUNWEAPON": return class'EDStuff.BetaShotgunWeapon'.default.PickupClass;
		case "EDSTUFF.DYNAMITEWEAPON": return class'EDStuff.DynamiteWeapon'.default.PickupClass;
		case "EDSTUFF.GSELECTWEAPON": return class'EDStuff.GSelectWeapon'.default.PickupClass;
		case "EDSTUFF.GRENADELAUNCHERWEAPON": return class'EDStuff.GrenadeLauncherWeapon'.default.PickupClass;
		case "EDSTUFF.MP5WEAPON": return class'EDStuff.MP5Weapon'.default.PickupClass;
		case "EDSTUFF.SHEARSWEAPON": return class'EDStuff.ShearsWeapon'.default.PickupClass;
		case "INVENTORY.BATONWEAPON": return class'Inventory.BatonWeapon'.default.PickupClass;
		case "INVENTORY.KEVLARINV": return class'Inventory.KevlarInv'.default.PickupClass;
		case "INVENTORY.BODYARMORINV": return class'Inventory.BodyArmorInv'.default.PickupClass;
		case "INVENTORY.BOXLAUNCHERWEAPON": return class'Inventory.BoxLauncherWeapon'.default.PickupClass;
		case "INVENTORY.CATNIPINV": return class'Inventory.CatnipInv'.default.PickupClass;
		case "INVENTORY.COPCLOTHESINV": return class'Inventory.CopClothesInv'.default.PickupClass;
		case "INVENTORY.COPRADARPLUGINV": return class'Inventory.CopRadarPlugInv'.default.PickupClass;
		case "INVENTORY.COWHEADWEAPON": return class'Inventory.CowHeadWeapon'.default.PickupClass;
		case "INVENTORY.CRACKINV": return class'Inventory.CrackInv'.default.PickupClass;
		case "INVENTORY.DONUTINV": return class'Inventory.DonutInv'.default.PickupClass;
		case "INVENTORY.FASTFOODINV": return class'Inventory.FastFoodInv'.default.PickupClass;
		case "INVENTORY.GASCANWEAPON": return class'Inventory.GasCanWeapon'.default.PickupClass;
		case "INVENTORY.GRENADEWEAPON": return class'Inventory.GrenadeWeapon'.default.PickupClass;
		case "INVENTORY.GUNRADARPLUGINV": return class'Inventory.GunRadarPlugInv'.default.PickupClass;
		case "INVENTORY.LAUNCHERWEAPON": return class'Inventory.LauncherWeapon'.default.PickupClass;
		case "INVENTORY.MACHINEGUNWEAPON": return class'Inventory.MachineGunWeapon'.default.PickupClass;
		case "INVENTORY.MEDKITINV": return class'Inventory.MedKitInv'.default.PickupClass;
		case "INVENTORY.MOLOTOVWEAPON": return class'Inventory.MolotovWeapon'.default.PickupClass;
		case "INVENTORY.MONEYINV": return class'Inventory.MoneyInv'.default.PickupClass;
		case "INVENTORY.MRDKNADEWEAPON": return class'Inventory.MrDKNadeWeapon'.default.PickupClass;
		case "INVENTORY.NAPALMWEAPON": return class'Inventory.NapalmWeapon'.default.PickupClass;
		case "INVENTORY.PISTOLWEAPON": return class'Inventory.PistolWeapon'.default.PickupClass;
		case "INVENTORY.PIZZAINV": return class'Inventory.PizzaInv'.default.PickupClass;
		case "INVENTORY.PLAGUEWEAPON": return class'Inventory.PlagueWeapon'.default.PickupClass;
		case "INVENTORY.RADARINV": return class'Inventory.RadarInv'.default.PickupClass;
		case "INVENTORY.RADARTARGETINV": return class'Inventory.RadarTargetInv'.default.PickupClass;
		case "INVENTORY.RIFLEWEAPON": return class'Inventory.RifleWeapon'.default.PickupClass;
		case "INVENTORY.SCISSORSWEAPON": return class'Inventory.ScissorsWeapon'.default.PickupClass;
		case "INVENTORY.SHOCKERWEAPON": return class'Inventory.ShockerWeapon'.default.PickupClass;
		case "INVENTORY.SHOTGUNWEAPON": return class'Inventory.ShotGunWeapon'.default.PickupClass;
		case "INVENTORY.SHOVELWEAPON": return class'Inventory.ShovelWeapon'.default.PickupClass;
	}
	return None;
}

// Inspect the mesh's skin slots once on approach. A pickup can override
// the base materials, for example the individual radar cartridges.
function bool BindSkins(APGameInfo.PreviewModel Item)
{
	local string Rest, Path;
	local int i, Pos;
	local Material Skin;

	if (Opacity == None)
		Opacity = new(self) class'ConstantColor';
	Opacity.Color.A = 0;
	Rest = Item.Model.GetPropertyText("Materials");
	Skins.Length = 0;
	while (Rest != "")
	{
		Pos = InStr(Rest, "Material=");
		if (Pos < 0)
			break;
		if (i >= 8)
			return false;
		Rest = Mid(Rest, Pos + 9);
		Pos = InStr(Rest, "'");
		if (Pos < 0)
			return false;
		Rest = Mid(Rest, Pos + 1);
		Pos = InStr(Rest, "'");
		if (Pos < 0)
			return false;
		Path = Left(Rest, Pos);
		Rest = Mid(Rest, Pos + 1);
		Skin = None;
		if (Item.Kind != None && i < Item.Kind.default.Skins.Length)
			Skin = Item.Kind.default.Skins[i];
		if (Skin == None)
			Skin = Material(FindObject(Path, class'Material'));
		if (Skin == None)
			return false;
		// The magazine has one skin. Tint only this actor's copy, both
		// during the fade and when it switches to the opaque material.
		if (Item.bTrap)
		{
			if (TrapSkin == None)
			{
				TrapSkin = new(self) class'Combiner';
				TrapSkin.CombineOperation = CO_Multiply;
				TrapSkin.AlphaOperation = AO_Use_Alpha_From_Material1;
				// One constant supplies RGB for the tint and A for the fade.
				TrapSkin.Material2 = Opacity;
				Opacity.Color.R = TrapBrightness;
				Opacity.Color.G = TrapBrightness;
				Opacity.Color.B = TrapBrightness;
			}
			TrapSkin.Material1 = Skin;
			Skin = TrapSkin;
		}
		BaseSkins[i] = Skin;
		if (Shader(Skin) != None && Shader(Skin).Diffuse != None)
			Skin = Shader(Skin).Diffuse;
		if (MeshFade[i] == None)
			MeshFade[i] = new(self) class'Shader';
		MeshFade[i].Diffuse = Skin;
		MeshFade[i].Opacity = Opacity;
		Skins[i] = MeshFade[i];
		i++;
	}
	return i > 0;
}

// Center miniature scenery and turn flat paper faces up toward the player.
// Always reset the pooled actor, including the scale left by the previous pickup.
function PositionModel(APGameInfo.PreviewModel Item)
{
	local class<Pickup> Kind;
	local float Size;

	Kind = Item.Kind;
	Tilt = 0;
	BankAngle = 0;
	PrePivot = vect(0,0,0);
	Size = 1;
	SetDrawScale3D(vect(1,1,1));
	if (Kind != None)
	{
		PrePivot = Kind.default.PrePivot;
		Size = Kind.default.DrawScale;
		SetDrawScale3D(Kind.default.DrawScale3D);
	}

	if (Item.Model == StaticMesh'Timb_mesh.bank.money_bag')
	{
		Size = 0.41;
		PrePivot.Z = 5;
	}
	else if (Item.Model == StaticMesh'Timb_mesh.signs.confessional_sign1')
	{
		Size = 0.31;
		PrePivot.Z = 59;
	}
	else if (Item.Model == StaticMesh'Zo_Highland_Meshes.Cemetary.zo_dad_headstone')
	{
		Size = 0.21;
		PrePivot.Z = 92;
	}
	else if (Item.Model == StaticMesh'Timb_mesh.vote.votingbooth_dawn')
	{
		Size = 0.29;
		PrePivot.Z = 74;
	}
	else if (Kind == class'Inventory.TreePickup')
	{
		Size = 0.25;
		PrePivot.Z = 82;
	}
	else if (Kind == class'Inventory.PillsPickup')
	{
		Size = 3;
		PrePivot.Z = 2;
	}
	else if (Kind == class'Inventory.NapalmPickupErrand')
	{
		Size = 1;
		PrePivot.Z = 11;
	}
	else if (Kind == class'Inventory.PaycheckPickup')
	{
		Size = 1.45;
		PrePivot = vect(4.5,1.2,0);
		BankAngle = -14000;
	}
	else if (Kind == class'Inventory.CitationPickup' || Kind == class'Inventory.LibraryBookPickup'
		|| Kind == class'Inventory.GaryBookPickup' || Kind == class'Inventory.ClipboardPickup')
	{
		BankAngle = -14000;
		if (Kind == class'Inventory.ClipboardPickup')
		{
			Size = 0.8;
			PrePivot.Y = -4;
		}
		else if (Kind == class'Inventory.CitationPickup')
			PrePivot = vect(5,-7,0);
	}
	else if (Kind == class'Inventory.ParcelPickup' || Kind == class'Inventory.SteakPickup')
		BankAngle = -11500;
	else if (Kind != None && (ClassIsChildOf(Kind, class'P2WeaponPickup') || Kind == class'Inventory.MachinegunAmmoPickup'))
		Tilt = 16384;
	SetDrawScale(Size);
}

// The GREY list can change after a preview has already faded in.
function SyncTokenSkin(Texture SpriteSkin)
{
	local Texture T;

	if (StaticMesh != StaticMesh'Archipelago.APTokenMark')
		return;
	T = Texture'Archipelago.APTokenColor';
	if (SpriteSkin == Texture'Archipelago.APLogoGrey')
		T = Texture'Archipelago.APTokenGrey';
	BaseSkins[0] = T;
	MeshFade[0].Diffuse = T;
	if (Blend >= 1)
		Skins[0] = T;
}

function bool ShowItem(APTokenSprite S, APGameInfo.PreviewModel Item)
{
	if (Item.Model == None || !BindSkins(Item))
		return false;
	if (LogoFade == None)
		LogoFade = Spawn(class'APPreviewFade', self,, S.Location);
	if (LogoFade == None)
		return false;
	LogoFade.SetLocation(S.Location);
	Logo = S;
	S.Preview = self;
	Blend = 0;
	YawAngle = 0;
	SetStaticMesh(Item.Model);
	SyncTokenSkin(Texture(S.Texture));
	PositionModel(Item);
	SetLocation(S.Location);
	Enable('Tick');
	return true;
}

function ReleaseLogo()
{
	if (Logo != None)
	{
		Logo.Preview = None;
		Logo.bHidden = false;
		Logo = None;
	}
	if (LogoFade != None)
		LogoFade.bHidden = true;
	bHidden = true;
	Disable('Tick');
}

event Tick(float DeltaTime)
{
	local P2Player PC;
	local float D, Goal, Step, A;
	local bool bWasFull;
	local int i;
	local rotator R;

	if (Logo == None || Logo.Target == None || Logo.Target.bDeleteMe
		|| LogoFade == None || Opacity == None)
	{
		ReleaseLogo();
		return;
	}
	PC = APGameInfo(Level.Game).GetPlayer();
	if (PC == None || PC.Pawn == None)
	{
		ReleaseLogo();
		return;
	}
	D = VSize(PC.Pawn.Location - Logo.Location);
	Goal = FClamp((StartDistance - D) / (StartDistance - FullDistance), 0, 1);
	bWasFull = Blend >= 1;
	Step = DeltaTime * 2.0;
	Blend += FClamp(Goal - Blend, -Step, Step);
	if (Blend <= 0 && D > StartDistance + 48)
	{
		ReleaseLogo();
		return;
	}
	A = Blend * Blend * (3 - 2 * Blend);
	Logo.bHidden = A > 0;
	LogoFade.SetOpacity(Texture(Logo.Texture), byte(255 * (1 - A)));
	if (!Logo.bHidden)
		LogoFade.bHidden = true;
	Opacity.Color.A = byte(255 * A);
	if (bWasFull != (Blend >= 1))
	{
		for (i = 0; i < Skins.Length; i++)
		{
			if (Blend >= 1)
				Skins[i] = BaseSkins[i];
			else
				Skins[i] = MeshFade[i];
		}
	}
	bHidden = (A <= 0);
	YawAngle += DeltaTime * 16384;
	if (YawAngle >= 65536)
		YawAngle -= 65536;
	// Keep the mark readable as it turns. Start aligned with the fading sprite.
	if (StaticMesh == StaticMesh'Archipelago.APTokenMark')
	{
		R = rotator(Logo.Location - PC.Pawn.Location - vect(0,0,1) * PC.Pawn.BaseEyeHeight);
		R.Roll = -R.Pitch;
		R.Pitch = 0;
		R.Yaw += 49152 + int(9000 * A * Sin(YawAngle * 0.0000958738));
	}
	else
	{
		// Thin paper can be one-sided. Turn the printed face toward the
		// viewer and let it rock gently instead of disappearing mid-spin.
		if (BankAngle != 0)
		{
			R = rotator(Logo.Location - PC.Pawn.Location);
			R.Yaw += 49152 + int(3600 * Sin(YawAngle * 0.0000958738));
		}
		else
			R.Yaw = int(YawAngle);
		R.Pitch = Tilt;
		R.Roll = BankAngle;
	}
	SetRotation(R);
	if (Location != Logo.Location)
	{
		SetLocation(Logo.Location);
		LogoFade.SetLocation(Logo.Location);
	}
}

function Destroyed()
{
	ReleaseLogo();
	if (LogoFade != None)
		LogoFade.Destroy();
	Super.Destroyed();
}

defaultproperties
{
	StartDistance=380
	bHidden=true
	bStatic=false
	bNoDelete=false
	bMovable=true
	bAlwaysTick=true
	RemoteRole=ROLE_None
	DrawType=DT_StaticMesh
	bUnlit=true
	bUseLightingFromBase=false
	bAcceptsProjectors=false
	bShadowCast=false
	bCollideWorld=false
	bCollideActors=false
	bBlockActors=false
	bBlockPlayers=false
	bProjTarget=false
	CollisionRadius=1
	CollisionHeight=1
}
