class RPGSpectatorInfo extends Info;

//Spectators have no pawn, so MutTitanRPG never creates an RPGPlayerReplicationInfo for them and their
//client never asks for the tier tables. The server spawns one of these owned by each such PlayerController;
//the owning client asks for the tables once, and the server answers with the same batches the RPRI sends.

var bool bTablesRequested;  //Client: the tables have been requested
var bool bTickLogged;       //Client: the first-tick diagnostic has been written
var bool bDebugLog;         //set by the server from MutTitanRPG.bDebugLog; replicated so the client logs too

const TABLE_BATCH = 8;

replication
{
	reliable if(Role == ROLE_Authority)
		ClientReceiveMonsterNames, ClientReceiveTierTitles, ClientReceiveWeaponTitles, ClientReceiveFirstTierBonus, bDebugLog;
	reliable if(Role < ROLE_Authority)
		ServerRequestTierTables;
}

simulated event PostBeginPlay()
{
	Super.PostBeginPlay();
	if(bDebugLog && Role < ROLE_Authority)
		Log("RPGSpectatorInfo: client received info, owner=" $ Owner $ " localPC=" $ Level.GetLocalPlayerController(), 'TitanRPG');
}

simulated event Tick(float dt)
{
	if(Role < ROLE_Authority && bDebugLog && !bTickLogged)
	{
		bTickLogged = true;
		Log("RPGSpectatorInfo: client tick role=" $ Role $ " remoteRole=" $ RemoteRole $ " owner=" $ Owner $ " localPC=" $ Level.GetLocalPlayerController(), 'TitanRPG');
	}
	if(Role < ROLE_Authority && !bTablesRequested && Owner != None && Owner == Level.GetLocalPlayerController())
	{
		bTablesRequested = true;
		if(bDebugLog)
			Log("RPGSpectatorInfo: requesting tier tables from server", 'TitanRPG');
		ServerRequestTierTables();
	}
}

//Server: sends the monster name table, pet tier titles and weapon tier titles to the owning client
function ServerRequestTierTables()
{
	local int i, Count;

	if(bDebugLog)
		Log("RPGSpectatorInfo: server sending tier tables to " $ Owner, 'TitanRPG');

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
	if(bDebugLog && Start == 0)
		Log("RPGSpectatorInfo: client receiving monster name batches", 'TitanRPG');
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
	bOnlyRelevantToOwner=False
	bAlwaysRelevant=True
	RemoteRole=ROLE_AutonomousProxy	//the owning client must be autonomous to call ServerRequestTierTables; others get SimulatedProxy
	NetUpdateFrequency=1
}
