// One check per chapter. Internal transitions and backtracking are not clears.
class APWeekend extends Object;

var int MissionCount;
var int SundayStart;

var string EntryMap[13];
var string Mission[13];

static function string MapLeaf(string URL)
{
    local int i;
    i = InStr(URL, "?");
    if (i >= 0) URL = Left(URL, i);
    i = InStr(URL, "#");
    if (i >= 0) URL = Left(URL, i);
    if (Right(URL, 4) ~= ".fuk") URL = Left(URL, Len(URL)-4);
    return Caps(URL);
}

static function int Chapter(string URL)
{
    local int i;
    URL = MapLeaf(URL);
    if (URL == "TRAININGCAMP-PART2" || URL == "TRAININGCAMP-PART3"
        || URL == "TRAININGCAMP2" || URL == "TRAININGCAMP3" || URL == "TRAININGCAMP4")
        return 7;
    if (URL == "MILITARYBASE2" || URL == "MILITARYBASE3" || URL == "MILITARYBASE4")
        return 8;
    for (i=0; i<default.MissionCount; i++)
        if (URL ~= default.EntryMap[i]) return i;
    return -1;
}

static function string EntryURL(int i)
{
    if (i == 0) return default.EntryMap[i];
    if (i == 3) return default.EntryMap[i] $ "#Pad2?peer";
    return default.EntryMap[i] $ "#Pad1?peer";
}

static function string CheckKey(int Index)
{
    return "AW_" $ Caps(default.EntryMap[Index]);
}

static function int ClearedChapter(string FromMap, string URL)
{
    local int i;
    FromMap = MapLeaf(FromMap);
    URL = MapLeaf(URL);
    i = Chapter(FromMap);
    if (i < 0) return -1;
    if (i == 7 && FromMap != "TRAININGCAMP4") return -1;
    if (i == 8 && FromMap != "MILITARYBASE4") return -1;
    if (FromMap == "COWPASTURE" && URL == "MOVIEPIGEONS") return i;
    if (FromMap == "BRIDGE" && URL == "MOVIEOUTRO") return i;
    if (i+1 < default.MissionCount && URL ~= default.EntryMap[i+1]) return i;
    return -1;
}

static function int CountDone(int Mask)
{
    local int i, N;
    for (i=0; i<default.MissionCount; i++)
        if ((Mask & (1 << i)) != 0) N++;
    return N;
}

defaultproperties
{
    MissionCount=13
    SundayStart=5
    EntryMap(0)="Hospital"
    EntryMap(1)="LowerParadise"
    EntryMap(2)="CowPasture"
    EntryMap(3)="LowerParadise2"
    EntryMap(4)="Gayfish"
    EntryMap(5)="VincesHouse"
    EntryMap(6)="ElephantPreserve"
    EntryMap(7)="TrainingCamp-part1"
    EntryMap(8)="MilitaryBase"
    EntryMap(9)="LowerParadise3"
    EntryMap(10)="Gayfish2"
    EntryMap(11)="DogPound"
    EntryMap(12)="Bridge"
    Mission(0)="Get out of the hospital"
    Mission(1)="Cross Lower Paradise"
    Mission(2)="Clear the cow pasture"
    Mission(3)="Back through Paradise"
    Mission(4)="Publisher offices"
    Mission(5)="Vince's house"
    Mission(6)="Elephant preserve"
    Mission(7)="Training camp"
    Mission(8)="Military base"
    Mission(9)="Return to Paradise"
    Mission(10)="Return to the offices"
    Mission(11)="Rescue Champ"
    Mission(12)="Cross the bridge"
}
