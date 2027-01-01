class APWeekendTestPlayer extends APDudePlayer;

var float NextMapCheck;

function PlayerTick(float DeltaTime)
{
    Super.PlayerTick(DeltaTime);
    if (Level.TimeSeconds < NextMapCheck || P2Pawn(Pawn) == None || Pawn.Health <= 0)
        return;
    NextMapCheck = Level.TimeSeconds + 1;
    if (class'APWeekend'.static.Chapter(Level.Game.GetURLMap()) >= 0
        && Pawn.FindInventoryType(class'MapInv') == None)
        P2Pawn(Pawn).CreateInventory("Inventory.MapInv");
    if (InStr(Caps(Level.GetLocalURL()), "AWTEST=1") >= 0)
    {
        if (Level.TimeSeconds > 3 && APWeekendTest(Level.Game).ChapterTokens(0) >= 0)
        {
            if (class'APWeekend'.static.Chapter(GetURLMap()) == 0)
            {
                NextMapCheck = Level.TimeSeconds + 60;
                APWeekendTest(Level.Game).SendPlayerTo(self, "LowerParadise#Pad1?peer?AWTest=1");
            }
            else
                RequestMap();
        }
    }
}
