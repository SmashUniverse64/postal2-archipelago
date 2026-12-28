///////////////////////////////////////////////////////////////////////////////
// Shared upright firework for the pickup, item preview and flight.
///////////////////////////////////////////////////////////////////////////////
class APHintFlarePickup extends P2PowerupPickup;

#exec Texture Import File=Textures\APHintFlareSkin.tga Name=APHintFlareSkin Mips=On DXT=1
#exec NEW StaticMesh File=Models\APHintFlare.ase Name=APHintFlare

defaultproperties
{
	InventoryType=class'Archipelago.APHintFlareInv'
	PickupMessage="You got a Hint Flare."
	DrawType=DT_StaticMesh
	StaticMesh=StaticMesh'Archipelago.APHintFlare'
	Skins(0)=Texture'Archipelago.APHintFlareSkin'
	DrawScale=1.0
	AmbientGlow=80
	bRecordAfterPickup=false
	bAllowMovement=true
	CollisionRadius=18
	CollisionHeight=22
	MaxDesireability=0.4
}
