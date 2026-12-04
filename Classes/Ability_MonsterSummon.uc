class Ability_MonsterSummon extends RPGAbility
	DependsOn(Artifact_SummonMonster);

var config float MonsterSkill;

//Kills with a summoned monster class needed before it is discovered
var config int DiscoverKills;
//Range of the random adrenaline cost and cooldown rolled on each manual spawn
var config int DiscoverCostMin, DiscoverCostMax;
var config int DiscoverCooldownMin, DiscoverCooldownMax;

//True while the monster class is still listed in FriendlyMonsterPickup.PossibleTypes
static function bool IsPickupMonster(class<Monster> MonsterClass)
{
	local int i;

	for(i = 0; i < class'FriendlyMonsterPickup'.default.PossibleTypes.Length; i++)
	{
		if(class'FriendlyMonsterPickup'.default.PossibleTypes[i] == MonsterClass)
			return true;
	}
	return false;
}

static function bool MonsterNameBefore(string A, string B)
{
	local int i, ca, cb;

	A = Caps(A);
	B = Caps(B);
	for(i = 0; i < Len(A) && i < Len(B); i++)
	{
		ca = Asc(Mid(A, i, 1));
		cb = Asc(Mid(B, i, 1));
		if(ca != cb)
			return ca < cb;
	}
	return Len(A) < Len(B);
}

//Copies a player's discovered monsters and their cost/cooldown ranges into the summon artifact.
//The most recently discovered monster is listed first; the rest are sorted alphabetically.
//Monsters removed from FriendlyMonsterPickup stay in the player's data but are not offered.
static function FillArtifact(Artifact_SummonMonster Artifact, RPGPlayerReplicationInfo RPRI)
{
	local int i, j, n;
	local Artifact_SummonMonster.MonsterTypeStruct M, Held;

	Artifact.MonsterTypes.Length = 0;
	if(RPRI == None || RPRI.DataObject == None)
		return;

	n = RPRI.DataObject.DM.Length;
	for(i = 0; i < n; i++)
	{
		M.MonsterClass = RPRI.DataObject.DM[n - 1 - i];
		if(!IsPickupMonster(M.MonsterClass))
			continue;

		M.DisplayName = RPRI.DataObject.DN[n - 1 - i];
		M.CostMin = default.DiscoverCostMin;
		M.CostMax = default.DiscoverCostMax;
		M.CooldownMin = default.DiscoverCooldownMin;
		M.CooldownMax = default.DiscoverCooldownMax;
		Artifact.MonsterTypes[Artifact.MonsterTypes.Length] = M;
	}

	//Insertion sort from index 2 on, so index 0 (most recent) stays first
	for(i = 2; i < Artifact.MonsterTypes.Length; i++)
	{
		Held = Artifact.MonsterTypes[i];
		for(j = i; j > 1 && MonsterNameBefore(Held.DisplayName, Artifact.MonsterTypes[j - 1].DisplayName); j--)
			Artifact.MonsterTypes[j] = Artifact.MonsterTypes[j - 1];
		Artifact.MonsterTypes[j] = Held;
	}
}

function ModifyPawn(Pawn Other)
{
	Super.ModifyPawn(Other);
	RPRI.QueueAbilityArtifact(Self);
}

function GrantArtifact(Pawn Other)
{
	local Artifact_SummonMonster Artifact;
	local bool bSelect;
	
	Artifact = Artifact_SummonMonster(Other.FindInventoryType(class'Artifact_SummonMonster'));
	if(Artifact != None)
	{
		bSelect = (Artifact == Other.SelectedItem);
		Artifact.Destroy();
	}
	
	if(!bSelect)
		bSelect = (Other.SelectedItem == None);
	
	Artifact = Other.Spawn(class'Artifact_SummonMonster');
	if(Artifact != None)
	{
		Artifact.bCanBeTossed = false;
		FillArtifact(Artifact, class'RPGPlayerReplicationInfo'.static.GetFor(Other.Controller));
		Artifact.GiveTo(Other);
		
		if(bSelect)
			Other.SelectedItem = Artifact;
	}
}

function ModifyMonster(Monster M, Pawn Master)
{
	MonsterController(M.Controller).InitializeSkill(MonsterSkill);
}

defaultproperties
{
	StatusIconClass=class'StatusIcon_Monsters'

	MonsterSkill=2
	AbilityName="Monster Discovery"
	Description="Summon friendly monsters you have discovered.|Spawn a random monster from a friendly monster pickup and get kills with it to discover that monster permanently. Discovery requires this ability."
	StartingCost=10
	CostAddPerLevel=5
	MaxLevel=3
	DiscoverKills=3
	DiscoverCostMin=10
	DiscoverCostMax=75
	DiscoverCooldownMin=5
	DiscoverCooldownMax=10
	Category=class'AbilityCategory_Monsters'
}
