///////////////////////////////////////////////////////////////////////////////
// DezNutts molded plastic organizer. Its origin is centered for AP token rotation.
///////////////////////////////////////////////////////////////////////////////
class APRepairPickup extends P2PowerupPickup;

#exec Texture Import File=Textures\APKitPlastic.tga Name=APKitPlastic Mips=On DXT=1
#exec NEW StaticMesh File=Models\APRepairCase.ase Name=APRepairCase

defaultproperties
{
	InventoryType=class'Archipelago.APRepairInv'
	PickupMessage="You got a Weapon Repair Kit."
	DrawType=DT_StaticMesh
	StaticMesh=StaticMesh'Archipelago.APRepairCase'
	Skins(0)=Texture'Archipelago.APKitPlastic'
	DrawScale=1.0
	AmbientGlow=80
	bRecordAfterPickup=false
	bAllowMovement=true
	CollisionRadius=22
	CollisionHeight=14
	MaxDesireability=0.5
}
