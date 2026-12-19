class RPGSpectatorInfo extends Info;

//Spectators have no pawn, so MutTitanRPG never creates an RPGPlayerReplicationInfo for them and their
//client never asks for the tier tables. The server spawns one of these owned by each such PlayerController;
//the owning client asks for the tables once, and the server answers with the same batches the RPRI sends.

var bool bTablesRequested;  //Client: the tables have been requested

const TABLE_BATCH = 8;

replication
{
	reliable if(Role == ROLE_Authority)
		ClientReceiveMonsterNames, ClientReceiveTierTitles, ClientReceiveWeaponTitles, ClientReceiveFirstTierBonus;
	reliable if(Role < ROLE_Authority)
		ServerRequestTierTables;
}

simulated event Tick(float dt)
{
	if(Role < ROLE_Authority && !bTablesRequested && Owner != None && Owner == Level.GetLocalPlayerController())
	{
		bTablesRequested = true;
		ServerRequestTierTables();
	}
}

//Server: sends the monster name table, pet tier titles and weapon tier titles to the owning client
function ServerRequestTierTables()
{
	local int i, Count;

	Count = class'MonsterNameTable'.default.MonsterNames.Length;
	for(i = 0; i < Count; i += TABLE_BATCH)
		ClientReceiveMonsterNames(i, class'MonsterNameTable'.static.PackBatch(i, TABLE_BATCH));

	Count = class'Ability_MonsterProficiency'.default.TierTitles.Length;
	for(i = 0; i < Count; i += TABLE_BATCH)
		ClientReceiveTierTitles(i, class'Ability_MonsterProficiency'.static.PackTierTitles(i, TABLE_BATCH));

	Count = class'Ability_WeaponProficiency'.default.TierTitles.Length;
	for(i = 0; i < Count; i += TABLE_BATCH)
		ClientReceiveWeaponTitles(i, class'Ability_WeaponProficiency'.static.PackTierTitles(i, TABLE_BATCH));

	ClientReceiveFirstTierBonus(class'Ability_MonsterProficiency'.default.TierHealthBonus[0], class'Ability_MonsterProficiency'.default.TierDamageBonus[0]);
}

simulated function ClientReceiveMonsterNames(int Start, string Packed)
{
	class'MonsterNameTable'.static.SetBatch(Start, Packed);
}

simulated function ClientReceiveTierTitles(int Start, string Packed)
{
	class'Ability_MonsterProficiency'.static.SetTierTitles(Start, Packed);
}

simulated function ClientReceiveWeaponTitles(int Start, string Packed)
{
	class'Ability_WeaponProficiency'.static.SetTierTitles(Start, Packed);
}

simulated function ClientReceiveFirstTierBonus(float Health, float Damage)
{
	class'Ability_MonsterProficiency'.static.SetFirstTierBonus(Health, Damage);
}

defaultproperties
{
	bOnlyRelevantToOwner=True
	bAlwaysRelevant=False
	RemoteRole=ROLE_SimulatedProxy
	NetUpdateFrequency=1
}
