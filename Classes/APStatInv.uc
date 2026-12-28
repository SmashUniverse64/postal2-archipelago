class APStatInv extends StatInv;

state Activated
{
	function LookAtIt()
	{
		local P2Player Player;
		local APGameInfo G;

		Player = P2Player(P2Pawn(Owner).Controller);
		if (Player == None)
			return;
		TurnOffHints();
		G = APGameInfo(Player.Level.Game);
		if (G != None)
			G.ShowClipboard(Player);
		else
			Player.DisplayStats();
	}

Begin:
	LookAtIt();
	GotoState('');
}

defaultproperties
{
	PowerupName="Archipelago Clipboard"
	PowerupDesc="View your multiworld status and change options."
	Hint1="Press %KEY_InventoryActivate%"
	Hint2="to view your Archipelago notes."
	bCanThrow=false
	bCannotBeStolen=true
	InventoryGroup=103
	GroupOffset=50
	Icon=texture'HUDPack.Icons.icon_inv_stat'
}
