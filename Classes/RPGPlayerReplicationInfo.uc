//If you were looking for RPGStatsInv, this replaces it. ~pd
class RPGPlayerReplicationInfo extends LinkedReplicationInfo
	DependsOn(RPGAbility)
	Config(TitanRPG);

//server
var RPGData DataObject;
var MutTitanRPG RPGMut;

var bool bImposter;

//logs Max Ammo cap changes in SweepOwnedAmmo; FALSE by default
var config bool bDebugAmmoLog;

//logs grant queue and inventory state in ModifyPlayer; FALSE by default
var config bool bDebugGrantLog;

//ammo class names with a stock MaxAmmo under 5 that still take Max Ammo (e.g. RFSystem's remote charge)
var config array<string> ExtraMaxAmmoClasses;

//Temporary bot: its level follows the human team average and is never saved
var bool bTempBot;
var bool bSpawnModify; //true only while ModifyPlayer applies abilities to a freshly spawned pawn

//PDP protection
var array<class<Weapon> > ThrownWeapons;

var RPGAIBuild AIBuild;
var int AIBuildAction;

var RPGPlayerLevelInfo PlayerLevel;

//Status icons
var array<RPGStatusIcon> Status;

struct ArtifactCooldown
{
	var class<RPGArtifact> AClass;
	var float TimeLeft;
};
var array<ArtifactCooldown> SavedCooldown;

//Favorite Weapons
struct FavoriteWeapon
{
	var class<Weapon> WeaponClass;
	var class<RPGWeaponModifier> ModifierClass;
};
var array<FavoriteWeapon> FavoriteWeapons;

//Weapon and Artifact Restoration
var int SummonPage; //server: last monster summon selection page, saved in RPGData
var int LoadoutPage; //server: last weapon loadout page, saved in RPGData

var Weapon SwitchToWeapon; //client

/*
	Weapon granting queue
	
	Abilities should no longer directly give weapons to the player, but queue them up
	using QueueWeapon. This allows for central handling of managing granted weapons, e.g.
	by the Favorite Weapon feature
*/
struct GrantWeapon
{
	var class<Weapon> WeaponClass;
	var class<RPGWeaponModifier> ModifierClass;
	var int Modifier;
	var int Ammo[2]; //extra ammo per fire mode. 0 = none, -1 = full
    var bool bForce;
    var bool bSaved; //regranted by Denial; replaces configability grants and ranks by SavedKills
    var int SavedKills;
    var bool bLoadout; //queued by the weapon loadout, so a swap can drop it before it is granted
};
var array<GrantWeapon> GrantQueue, GrantFavQueue;

//kills per weapon class this spawn, used to rank Denial's saved weapons
var array< class<Weapon> > SpawnKillWeapons;
var array<int> SpawnKillCounts;
var int WeaponGrantLimitInfo; //server's WeaponGrantLimit, replicated so the Denial description can show it
var array< class<Inventory> > GrantInvQueue; //non-weapon items (artifacts) paced with the weapon queue
var array<RPGAbility> GrantAbilityQueue; //abilities whose GrantArtifact() runs under the artifact budget

//parallel daredevil points counter
var int DaredevilPoints;

//to detect team changes
var int Team; //info holder for RPGRules, set each spawn
var bool bTeamChanged; //set by RPGRules, reset each spawn

//to detect weapon switches
var Weapon LastPawnWeapon;

//stuff that belongs to me
var array<Vehicle> Turrets;
var array<Monster> Monsters;
//Classes this player summoned most recently, newest last. Server only, lives as long as this RPRI (one match).
var array<class<Monster> > RecentSummons;
//Weapon loadout packs (AbilityCategory_Weapons) offered on this spawn, server only. Session only.
var array<RPGAbility> LoadoutPacks;
var bool bLoadoutPending; //menu open for this spawn
var RPGAbility LastLoadoutPack; //last pack chosen, granted when the menu is dismissed
var RPGAbility CurrentLoadoutPack; //pack granted this spawn, so a mid-spawn change knows what to swap out
var array<Weapon> LoadoutWeapons; //weapons CurrentLoadoutPack spawned itself, removed when it is swapped out
var array<ONSMineProjectile> Mines;
var array<RPGTotem> Totems;

//replicated
var int NumMonsters, NumTurrets, NumMines, NumTotems;
var bool bDiscoMode;

//stats
var int MaxMines, MaxMonsters, MaxTurrets, MaxTotems;

//determine if summons die on player death
var bool bMonstersDie, bTurretsDie, bTotemsDie;

var float HealingExpMultiplier;

//projectile handling
const PROJ_SEARCH_RADIUS = 2048;

struct ProjectileMod {
    var int NumTicks;
    
    var vector Location;
    var class<Projectile> Type;
    var Pawn Instigator;
    
    var float Vel;
    var name Flag;
    var class<Emitter> FXClass;
};
var array<ProjectileMod> ModifyProjectiles;

//replicated server->client
var Controller Controller;

//Per-owner ammo: stock weapons keep their ammo in Weapon.AmmoCharge[] (shared
//by every player), so Max Ammo / Arsenal / Resupply cannot tell owners apart.
//While the owner has one of those abilities, their weapons switch to
//per-pawn Ammunition instances. The server converts them; each client flips
//bNoAmmoInstances too and link Ammo[] to the owned instances, since neither is replicated.
var float NextAmmoSweep;
var PlayerReplicationInfo PRI;

var string RPGName;
var int RPGLevel, PointsAvailable, NeededExp;
var string HeldWeaponTitle; //tier word for the held weapon, computed on the server so server MasteryTiers/TierTitles apply to clients
var byte HeldWeaponTier;    //tier of the held weapon, 0 = Novice; replicated so clients can color the title
var string HeldWeaponName; //display name of that weapon, replicated because clients can't read other pawns' Weapon
//Second gun when dual-wielding (right hand); empty otherwise. HeldWeapon* above is the left hand.
var string HeldWeaponTitle2, HeldWeaponName2;
var byte HeldWeaponTier2;
var float NextHandCheck; //throttles the check for dual-wield gun swaps, which don't change Pawn.Weapon
var bool bHasWeaponProficiency; //replicated because ability levels bought after joining don't reach clients
var float NextProficiencyCheck; //HasAbility is a linear scan, so it is refreshed on a timer, not every tick
var float Experience;
var array<RPGAbility> Abilities;

var bool bGameEnded;

//replicated client->server
struct ArtifactOrderStruct
{
	var class<RPGArtifact> ArtifactClass;
	var string ArtifactID;
	var bool bShowAlways;
	var bool bNeverShow;
};
var array<ArtifactOrderStruct> ArtifactOrder;

//rebuild info
var bool bAllowRebuild;
var int RebuildCost;
var int RebuildMaxLevelLoss;

//client
var bool bClientSetup;
var float NextClientSetupTry; //retry interval while setup keeps failing
var bool bClientSyncDone;

var RPGInteraction Interaction;
var RPGMenu Menu;

var int AbilitiesReceived, AbilitiesTotal;

//One weapon or monster proficiency line for the Character tab, filled by the server (client-side copy)
struct ProficiencyEntry
{
	var bool bMonster;
	var string LabelText;
	var string TierTitle;
	var int Kills;
	var int NextTier; //kills needed for the next tier, -1 at max
};
var array<ProficiencyEntry> ProficiencyEntries;

var array<RPGAbility> AllAbilities;
var array<class<RPGArtifact> > AllArtifacts;

//adrenaline gain modification
var int AdrenalineBeforeKill;

//Sound
var Sound LevelUpSound;

//Text
var localized string GameRestartingText, ImposterText, LevelUpText, IntroText;

replication
{
	reliable if(Role == ROLE_Authority && bNetInitial)
		Controller, PRI, RPGName,
		bAllowRebuild, RebuildCost, RebuildMaxLevelLoss;
	reliable if(Role == ROLE_Authority && bNetDirty)
		bImposter, RPGLevel, Experience, PointsAvailable, NeededExp,
		bGameEnded, HeldWeaponTitle, HeldWeaponTier, HeldWeaponName, bHasWeaponProficiency,
		WeaponGrantLimitInfo,
		HeldWeaponTitle2, HeldWeaponTier2, HeldWeaponName2,
		NumMines, NumMonsters, NumTurrets, NumTotems,
		MaxMines, MaxTurrets, MaxMonsters, MaxTotems,
        bDiscoMode;
	reliable if(Role == ROLE_Authority)
		ClientReceiveMonsterNames, ClientReceiveTierTitles, ClientReceiveWeaponTitles, ClientReceiveFirstTierBonus,
		ClientReceiveProficiencyEntry, ClientProficiencyDone,
		ClientReInitMenu, ClientEnableRPGMenu,
		ClientNotifyExpGain, ClientShowHint,
		ClientSetName, ClientGameEnded,
		ClientCheckArtifactClass,
		ClientSwitchToWeapon, //moved from TitanPlayerController for better compatibility
		ClientCreateStatusIcon, ClientRemoveStatusIcon,
		ClientShowSelection, ClientCloseSelection, //artifact selection menu
		ClientBeginLoadout, ClientAddLoadoutOption, ClientCloseLoadout, //weapon loadout menu
        ClientSyncProjectile;
	reliable if(Role < ROLE_Authority)
		ServerBuyAbility, ServerNoteActivity,
		ServerSwitchBuild, ServerResetData, ServerRebuildData, ServerSetSummonPage,
		ServerClearArtifactOrder, ServerAddArtifactOrderEntry, ServerSortArtifacts,
		ServerGetArtifact, ServerActivateArtifact, //moved from TitanPlayerController for better compatibility
		ServerDestroyTurrets, ServerKillMonsters, ServerDestroyTotems,
		ServerFavoriteWeapon, ServerCancelCombo, ServerRequestMonsterNames, ServerRequestProficiency,
		ServerSelectLoadout, ServerCloseLoadout, ServerBeginLoadoutChange, ServerSetLoadoutPage, ServerReopenLoadout;
}

//Client: set once the local player's names have been requested from the server
var bool bMonsterNamesRequested;

//Batch size for ClientReceiveMonsterNames
const MONSTER_NAME_BATCH = 8;

static function RPGPlayerReplicationInfo CreateFor(Controller C)
{
	local PlayerReplicationInfo PRI;
	local RPGPlayerReplicationInfo RPRI;

	PRI = C.PlayerReplicationInfo;
	
	if(PRI == None)
		return None;
	
	RPRI = GetForPRI(PRI);
	if(RPRI != None)
	{
		Warn(C.GetHumanReadableName() @ "already has an RPRI!");
		return None;
	}

	RPRI = C.Spawn(class'RPGPlayerReplicationInfo', C);
	RPRI.NextReplicationInfo = PRI.CustomReplicationInfo;
	PRI.CustomReplicationInfo = RPRI;

	return RPRI;
}

static function RPGPlayerReplicationInfo GetForPRI(PlayerReplicationInfo PRI)
{
	local LinkedReplicationInfo LRI;
	
	if(PRI != None)
	{
		for(LRI = PRI.CustomReplicationInfo; LRI != None; LRI = LRI.NextReplicationInfo)
		{
			if(RPGPlayerReplicationInfo(LRI) != None)
				return RPGPlayerReplicationInfo(LRI);
		}
	}
	return None;
}

static function RPGPlayerReplicationInfo GetFor(Controller C)
{
	if(C == None)
		return None;
	
	return GetForPRI(C.PlayerReplicationInfo);
}

//for clients
static function RPGPlayerReplicationInfo GetLocalRPRI(LevelInfo Level)
{
	return GetFor(Level.GetLocalPlayerController());
}

function ModifyStats()
{
	local int x;
	
	MaxMines = RPGMut.MaxMines;
	MaxMonsters = RPGMut.MaxMonsters;
	MaxTurrets = RPGMut.MaxTurrets;
	MaxTotems = RPGMut.MaxTotems;
    
    bMonstersDie = RPGMut.bMonstersDie;
    bTurretsDie = RPGMut.bTurretsDie;
    bTotemsDie = RPGMut.bTotemsDie;
	
	HealingExpMultiplier = class'RPGRules'.default.EXP_Healing;
	
	for(x = 0; x < Abilities.Length; x++)
	{
		if(Abilities[x].bAllowed)
			Abilities[x].ModifyRPRI();
	}
}

simulated event PreBeginPlay() {
    local int x;

    Super.PreBeginPlay();
    
    if(Role < ROLE_Authority) {
        x = InStr(string(default.class), ".");
        class'MutTitanRPG'.default.PackageName = Left(string(default.class), x);
    }
}

simulated event BeginPlay()
{
	local int i, NameTries;
	local string PlayerName;
	local RPGData data;

	Super.BeginPlay();
	
	if(Role == ROLE_Authority)
	{
		Controller = Controller(Owner);
		PRI = Controller.PlayerReplicationInfo;
		
		RPGMut = class'MutTitanRPG'.static.Instance(Level);
		if(RPGMut == None)
		{
			Warn("TitanRPG mutator no longer available - cancelling!");
			Destroy();
			return;
		}
		WeaponGrantLimitInfo = RPGMut.WeaponGrantLimit;

		//copy rebuild info for replication
		bAllowRebuild = RPGMut.bAllowRebuild;
		RebuildCost = RPGMut.RebuildCost;
		RebuildMaxLevelLoss = RPGMut.RebuildMaxLevelLoss;

		bGameEnded = false;
		bImposter = false;
		bTempBot = Controller.IsA('Bot') && RPGMut.ShouldBeTempBot(Controller);
		NameTries = 0;
		while(true)
		{
			//Safety: each pass renames the player with an "_Imposter" suffix,
			//so the name grows - but player names are capped (63 chars) and
			//ChangeName may truncate, which would repeat the same name forever.
			//Bail out after a few tries so this can never hang the server.
			NameTries++;
			if(NameTries > 8)
				break;
			
			PlayerName = RPGMut.ProcessPlayerName(Self);

			data = RPGData(FindObject("Package." $ PlayerName, class'RPGData'));
			if (data == None)
				data = new(None, PlayerName) class'RPGData';

			if(data.LV == 0) //new player
			{
				data.LV = RPGMut.StartingLevel;
				data.PA = RPGMut.StartingStatPoints + RPGMut.PointsPerLevel * (data.LV - 1);
				data.XN = RPGMut.GetRequiredXpForLevel(data.LV);
					
				if (PlayerController(Controller) != None)
					data.ID = PlayerController(Controller).GetPlayerIDHash();
				else
					data.ID = "Bot";
					
				break;
			}
			else //returning player
			{
				if((PlayerController(Controller) != None && !(PlayerController(Controller).GetPlayerIDHash() ~= data.ID)) ||
					(AIController(Controller) != None && data.ID != "Bot"))
				{
					//imposter using somebody else's name
					bImposter = true;
					
					if(PlayerController(Controller) != None)
						PlayerController(Controller).ClientOpenMenu(
							class'MutTitanRPG'.default.PackageName $ ".RPGImposterMessageWindow");
						
					//Level.Game.ChangeName(Controller, string(Rand(65535)), true); //That's gotta suck, having a number for a name
					Level.Game.ChangeName(Controller, Controller.GetHumanReadableName() $ "_Imposter", true);
				}
				else
					break;
			}
		}
		//A bot renamed off a player's record saves under its new "_Imposter" name
		if(AIController(Controller) != None)
			bImposter = false;
		
		//Instantiate abilities
		for(i = 0; i < RPGMut.Abilities.Length; i++)
		{
			AllAbilities[i] = Spawn(RPGMut.Abilities[i], Controller);
			AllAbilities[i].RPRI = Self;
			AllAbilities[i].Index = i;
			AllAbilities[i].bIsStat = (class'Util'.static.InArray(RPGMut.Abilities[i], RPGMut.Stats) >= 0);
		}

		if(bTempBot)
			LoadTempData();
		else
			LoadData(data);
		
		if(AIBuild != None)
		{
			if(Controller.IsA('Bot'))
				AIBuild.InitBot(Bot(Controller));
		
			AIBuild.Build(Self);
		}

		//Inform others
		PlayerLevel = Spawn(class'RPGPlayerLevelInfo');
		PlayerLevel.PRI = PRI;
		PlayerLevel.RPGLevel = RPGLevel;
		PlayerLevel.Experience = Experience;
		PlayerLevel.ExpNeeded = NeededExp;
		
		//1s cleanup timer - dead monsters/turrets/mines/totems are pruned
		//here instead of in Tick() (was running every frame)
		SetTimer(1.0, true);
	}
}

function Reset() {
    ServerKillMonsters();
    ServerDestroyTurrets();
    ServerDestroyTotems();
}

simulated event Destroyed()
{
	local LinkedReplicationInfo LRI;
	local int i;
	
	if(PRI != None)
	{
		if(PRI.CustomReplicationInfo == Self)
		{
			PRI.CustomReplicationInfo = NextReplicationInfo;
		}
		else
		{
			for(LRI = PRI.CustomReplicationInfo; LRI != None; LRI = LRI.NextReplicationInfo)
			{
				if(LRI.NextReplicationInfo == Self)
				{
					LRI.NextReplicationInfo = NextReplicationInfo;
					break;
				}
			}
		}
	}
	
	if(Role == ROLE_Authority)
	{
		for(i = 0; i < AllAbilities.Length; i++)
			AllAbilities[i].Destroy();
	
		PlayerLevel.Destroy();
	}
	
	if(Interaction != None)
		Interaction.Remove();
	
	Interaction = None;
	RPGMut = None;
	
	Status.Length = 0;
}

simulated function ClientCreateStatusIcon(class<RPGStatusIcon> IconType)
{
	local RPGStatusIcon Icon;
	local int i;
	
	if(PlayerController(Controller) == None)
        return; //not for bots
	
	for(i = 0; i < Status.Length; i++)
	{
		if(Status[i].class == IconType)
			return; //already got this one
	}
	
	Icon = new IconType;
	Icon.RPRI = Self;
	Icon.Initialize();
	Status[Status.Length] = Icon;
}

simulated function ClientRemoveStatusIcon(class<RPGStatusIcon> IconType)
{
	local int i;
	
	for(i = 0; i < Status.Length; i++)
	{
		if(Status[i].class == IconType)
		{
			Status.Remove(i, 1);
			return;
		}
	}
}

//clients only
simulated function class<RPGArtifact> GetArtifactClass(string ID)
{
	local int i;
	
	for(i = 0; i < AllArtifacts.Length; i++)
	{
		if(AllArtifacts[i].default.ArtifactID ~= ID)
			return AllArtifacts[i];
	}
	return None;
}

simulated event PostNetBeginPlay()
{
	Super.PostNetBeginPlay();
	
	if(Controller != None && Role == ROLE_Authority)
		Controller.AdrenalineMax = Controller.default.AdrenalineMax; //fix the build switching exploit
	
	if(Level.NetMode != NM_DedicatedServer)
		ClientSetup(); //try setup. if it fails, it's tried again every tick
}

//Server: sends the monster name table, pet tier titles and weapon tier titles to the requesting client in batches
function ServerRequestMonsterNames()
{
	local int i, Count, TitleCount, WeaponTitleCount;

	Count = class'MonsterNameTable'.default.MonsterNames.Length;
	for(i = 0; i < Count; i += MONSTER_NAME_BATCH)
		ClientReceiveMonsterNames(i, class'MonsterNameTable'.static.PackBatch(i, MONSTER_NAME_BATCH));

	TitleCount = class'Ability_MonsterProficiency'.default.TierTitles.Length;
	for(i = 0; i < TitleCount; i += MONSTER_NAME_BATCH)
		ClientReceiveTierTitles(i, class'Ability_MonsterProficiency'.static.PackTierTitles(i, MONSTER_NAME_BATCH));

	WeaponTitleCount = class'Ability_WeaponProficiency'.default.TierTitles.Length;
	for(i = 0; i < WeaponTitleCount; i += MONSTER_NAME_BATCH)
		ClientReceiveWeaponTitles(i, class'Ability_WeaponProficiency'.static.PackTierTitles(i, MONSTER_NAME_BATCH));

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

simulated function ClientSetup()
{
	local int x, i;
	local RPGReplicationInfo RRI;
	local class<RPGArtifact> AClass;
	local ArtifactOrderStruct OrderEntry;

	if(Controller == None || Controller.PlayerReplicationInfo == None)
		return; //wait

	RRI = class'RPGReplicationInfo'.static.Get(Level);
	if(Level.NetMode != NM_Standalone && RRI == None)
		return; //wait

	if(Role < ROLE_Authority && !bMonsterNamesRequested && Controller == Level.GetLocalPlayerController())
	{
		bMonsterNamesRequested = true;
		ServerRequestMonsterNames();
	}
	
	PRI = Controller.PlayerReplicationInfo;
	
	NextReplicationInfo = PRI.CustomReplicationInfo;
	PRI.CustomReplicationInfo = Self;
	
	if(xPlayer(Controller).ComboList[0] == class'ComboSpeed')
		xPlayer(Controller).ComboList[0] = class'RPGComboSpeed';
	
	if(Role < ROLE_Authority) //not offline
	{
		AbilitiesTotal = RRI.NumAbilities;
	
		for(x = 0; x < RRI.MAX_Artifacts && RRI.Artifacts[x] != None; x++)
			AllArtifacts[x] = RRI.Artifacts[x];
	}
	else if(Level.NetMode == NM_Standalone) //offline
	{
		AbilitiesTotal = RPGMut.Abilities.Length;
		AllArtifacts = RPGMut.Artifacts;
	}
	
	if(PlayerController(Controller) != None)
	{
		Interaction = RPGInteraction(
			PlayerController(Controller).Player.InteractionMaster.AddInteraction(
				string(class'RPGInteraction'), PlayerController(Controller).Player));
	}
	
	if(Interaction != None)
		Interaction.RPRI = Self;
	else
		Warn("Could not create RPGInteraction!");
	
	//build artifact order
	ArtifactOrder.Remove(0, ArtifactOrder.Length);
	ServerClearArtifactOrder();
	
	if(Interaction.CharSettings != None)
	{
		//load order from settings
		for(x = 0; x < Interaction.CharSettings.ArtifactOrderConfig.Length; x++)
		{
			AClass = GetArtifactClass(Interaction.CharSettings.ArtifactOrderConfig[x].ArtifactID);

			OrderEntry.ArtifactClass = AClass;
			OrderEntry.ArtifactID = Interaction.CharSettings.ArtifactOrderConfig[x].ArtifactID;
			OrderEntry.bShowAlways = Interaction.CharSettings.ArtifactOrderConfig[x].bShowAlways;
			OrderEntry.bNeverShow = Interaction.CharSettings.ArtifactOrderConfig[x].bNeverShow;
			
			ArtifactOrder[ArtifactOrder.Length] = OrderEntry;
			ServerAddArtifactOrderEntry(OrderEntry);
		}
		ServerSortArtifacts();
	}

	//add all artifacts that were not in the settings to the end
	for(x = 0; x < AllArtifacts.Length; x++)
	{
		i = FindOrderEntry(AllArtifacts[x]);
		if(i == -1)
		{
			OrderEntry.ArtifactClass = AllArtifacts[x];
			OrderEntry.ArtifactID = AllArtifacts[x].default.ArtifactID;
			OrderEntry.bShowAlways = false;
			
			ArtifactOrder[ArtifactOrder.Length] = OrderEntry;
			ServerAddArtifactOrderEntry(OrderEntry);
		}
	}

	//artifacts granted before the order reached the server (e.g. at spawn) must be re-sorted
	ServerSortArtifacts();
	
	if(AbilitiesReceived >= AbilitiesTotal || Role == ROLE_Authority)
		ClientEnableRPGMenu();
	
	bClientSetup = true;
}

simulated function int FindOrderEntry(class<RPGArtifact> AClass)
{
	local int i;
	
	for(i = 0; i < ArtifactOrder.Length; i++)
	{
		if(ArtifactOrder[i].ArtifactClass == AClass)
			return i;
	}
	return -1;
}

function ServerSortArtifacts()
{
	local Inventory Inv;
	local RPGArtifact A;
	local array<RPGArtifact> CurrentArtifacts;
	local int i;

	if(Controller.Pawn != None)
	{
		//strip out all artifacts
		Inv = Controller.Pawn.Inventory;
		while(Inv != None)
		{
			if(Inv.IsA('RPGArtifact'))
			{
				A = RPGArtifact(Inv);
				CurrentArtifacts[CurrentArtifacts.Length] = A;
				
				Inv = A.Inventory;
				
				A.StripOut();
			}
			else
			{
				Inv = Inv.Inventory;
			}
		}
		
		//sort them back in
		for(i = 0; i < CurrentArtifacts.Length; i++)
			CurrentArtifacts[i].SortIn();
	}
}

function ServerClearArtifactOrder()
{
	ArtifactOrder.Length = 0;
}

function ServerAddArtifactOrderEntry(ArtifactOrderStruct OrderEntry)
{
	local int i;
	local Inventory Inv;
	
	//find if already in the list
	for(i = 0; i < ArtifactOrder.Length; i++)
	{
		if(ArtifactOrder[i].ArtifactClass == OrderEntry.ArtifactClass)
			break;
	}

	if(Controller.Pawn != None)
	{
		Inv = Controller.Pawn.FindInventoryType(OrderEntry.ArtifactClass);
		
		if(Inv != None)
			Powerups(Inv).bActivatable = !OrderEntry.bNeverShow;
	}

	//i was set in for loop above
	ArtifactOrder[i] = OrderEntry;
}

simulated function ResendArtifactOrder()
{
	local int i;

	ServerClearArtifactOrder();
	for(i = 0; i < ArtifactOrder.Length; i++)
		ServerAddArtifactOrderEntry(ArtifactOrder[i]);
	
	ServerSortArtifacts();
}

function SaveCooldown(RPGArtifact A)
{
	local float TimeLeft;
	local ArtifactCooldown Cooldown;
	local int i;
	
	if(A.NextUseTime > Level.TimeSeconds)
	{
		TimeLeft = A.NextUseTime - Level.TimeSeconds;

		for(i = 0; i < SavedCooldown.Length; i++)
		{
			if(A.class == SavedCooldown[i].AClass)
			{
				SavedCooldown[i].TimeLeft = TimeLeft;
				return;
			}
		}
		
		Cooldown.AClass = A.class;
		Cooldown.TimeLeft = TimeLeft;
		SavedCooldown[SavedCooldown.Length] = Cooldown;
	}
}

function int GetSavedCooldown(class<RPGArtifact> AClass)
{
	local int i;
	
	for(i = 0; i < SavedCooldown.Length; i++)
	{
		if(AClass == SavedCooldown[i].AClass)
			return i;
	}
	
	return -1;
}

function ModifyArtifact(RPGArtifact A)
{
	local int i;
	
	ClientCheckArtifactClass(A.class);
	
	//Allow abilities to modify
	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyArtifact(A);
	}
	
	//Apply saved cooldown
	i = GetSavedCooldown(A.class);
	if(i >= 0)
	{
		A.ForceCooldown(SavedCooldown[i].TimeLeft);
		SavedCooldown.Remove(i, 1);
	}
	
	/*
		If bNeverShow setting is used, make it non-selectable
		bActivatable is unused by the artifact itself, but Powerups / PlayerController
		use it to determine whether an item can be selected using NextItem and PrevItem
	*/
	i = FindOrderEntry(A.class);
	A.bActivatable = !(i >= 0 && ArtifactOrder[i].bNeverShow);
}

simulated function ClientCheckArtifactClass(class<RPGArtifact> AClass)
{
	local ArtifactOrderStruct OrderEntry;

	//make sure that this artifact class gets listed in the order so the interaction shows it
	if(FindOrderEntry(AClass) == -1)
	{
		OrderEntry.ArtifactClass = AClass;
		OrderEntry.ArtifactID = AClass.default.ArtifactID;
		OrderEntry.bShowAlways = false;
		OrderEntry.bNeverShow = false;
		
		ArtifactOrder[ArtifactOrder.Length] = OrderEntry;
		ServerAddArtifactOrderEntry(OrderEntry);
	}

	ServerSortArtifacts();
}

simulated function ReceiveAbility(RPGAbility Ability)
{
	local int i;

	Ability.SetOwner(Controller);

	if(class'Util'.static.InArray(Ability, AllAbilities) == -1)
	{
		AbilitiesReceived++;
		AllAbilities[Ability.Index] = Ability;

		if(Ability.AbilityLevel > 0)
		{
			for(i = 0; i < Abilities.Length; i++)
			{
				if(Abilities[i].BuyOrderIndex > Ability.BuyOrderIndex)
					break;
			}
			Abilities.Insert(i, 1);
			Abilities[i] = Ability;
		}
	}
	else
	{
		Warn("Received ability" @ Ability @ "twice!");
	}
	
	if(AbilitiesReceived == AbilitiesTotal)
		ClientEnableRPGMenu();
}

simulated function CheckPlayerViewShake()
{
	local float ShakeScaling;

	if(Controller.IsA('PlayerController'))
	{
		ShakeScaling = VSize(PlayerController(Controller).ShakeRotMax) / 7500.0f;
		if(ShakeScaling > 1.0f)
		{
			PlayerController(Controller).ShakeRotMax /= ShakeScaling;
			PlayerController(Controller).ShakeRotTime /= ShakeScaling;
			PlayerController(Controller).ShakeOffsetMax /= ShakeScaling;
		}
	}
}

simulated event Tick(float dt)
{
    local Weapon W;
    local RPGWeaponModifier WM;
    local bool bWasActive;
	local Inventory Inv;
	local int x;

	if(Interaction != None && Level.NetMode != NM_DedicatedServer)
		Interaction.ArtifactHoldTick();

	if(Level.NetMode != NM_DedicatedServer)
	{
		if(!bClientSetup && Level.TimeSeconds >= NextClientSetupTry)
		{
			NextClientSetupTry = Level.TimeSeconds + 0.2;
			ClientSetup();
		}
		
		if(SwitchToWeapon != None) //wait until it arrived in the inventory?
		{
			if(Controller.Pawn != None)
			{
				for(Inv = Controller.Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
				{
					if(Inv == SwitchToWeapon)
					{
						PerformWeaponSwitch(SwitchToWeapon);
						SwitchToWeapon = None;
						break;
					}
				}
			}
		}
		
		//Tick status icons
		for(x = 0; x < Status.Length; x++) {
			if(Status[x].bShouldTick)
				Status[x].Tick(dt);
		}
	}
	
	if(Controller == None)
	{
		Destroy();
		return;
	}
	
	CheckPlayerViewShake();

	if(Level.TimeSeconds >= NextAmmoSweep) {
		NextAmmoSweep = Level.TimeSeconds + 0.5;
		SweepOwnedAmmo();
	}
    
    if(Role < ROLE_Authority && ModifyProjectiles.Length > 0) {
        ProcessProjectileMods();
    }
	
	if(Role == ROLE_Authority)
	{
		if(Level.TimeSeconds >= NextProficiencyCheck)
		{
			NextProficiencyCheck = Level.TimeSeconds + 0.5;
			bHasWeaponProficiency = HasAbility(class'Ability_WeaponProficiency') > 0;
		}

		//Dual-wield gun swaps don't change Pawn.Weapon, so refresh the held guns on a short timer
		if(Level.TimeSeconds >= NextHandCheck)
		{
			NextHandCheck = Level.TimeSeconds + 0.25;
			if(Controller.Pawn != None && Controller.Pawn.Weapon != None && Controller.Pawn.Weapon.IsA('dw_DualWeapon'))
				UpdateMasteryTier();
		}

		//Check weapon
		if(Controller.Pawn != None && !Controller.Pawn.IsA('Vehicle'))
		{
            W = Controller.Pawn.Weapon;
			if(W != LastPawnWeapon)
			{
				if(W != None)
				{
                    if(W.IsA('TransLauncher') && W.OldWeapon == None && LastPawnWeapon != None) {
                        Log("Force set old weapon on translocator:" @ LastPawnWeapon);
                        W.OldWeapon = LastPawnWeapon;
                    }
                
                    //Maybe stop weapon modifier
                    WM = class'RPGWeaponModifier'.static.GetFor(W);
                    if(WM != None && WM.bActive) {
                        Log("Restarting weapon modifier for" @ W);
                        bWasActive = true;
                        WM.StopEffect();
                    }
                    
                    //Apply modifiers
					for(x = 0; x < Abilities.Length; x++)
					{
						if(Abilities[x].bAllowed)
							Abilities[x].ModifyWeapon(W);
					}
                    
                    //Restart weapon modifier
                    if(WM != None && bWasActive) {
                        WM.StartEffect();
                    }
				}
                
				LastPawnWeapon = W;
                UpdateMasteryTier();
			}
		}
		else if(Controller.Pawn == None)
		{
			LastPawnWeapon = None;
		}
		
	}
}

//Runs once per second on the server. Periodic bookkeeping that used to
//run inside Tick() EVERY FRAME was moved here: dead monster/turret/mine/
//totem cleanup (array scans + Remove() shifts) and the daredevil XP check.
//Scanning the same small arrays ~20x per second per player was pure wasted
//work for the server.
function Timer()
{
	local int x;
	
	//Clean monsters
	PruneDeadMonsters();

	if(GrantFavQueue.Length > 0 || GrantQueue.Length > 0 || GrantInvQueue.Length > 0 || GrantAbilityQueue.Length > 0)
		ProcessGrantQueue(); //drain paced weapon and item grants
	
	//Clean turrets
	x = 0;
	while(x < Turrets.Length)
	{
		if(Turrets[x] == None)
		{
			NumTurrets--;
			Turrets.Remove(x, 1);
		}
		else
			x++;
	}

	//Clean mines
	x = 0;
	while(x < Mines.Length)
	{
		if(Mines[x] == None)
		{
			NumMines--;
			Mines.Remove(x, 1);
		}
		else
			x++;
	}
	
	//Clean totems
	x = 0;
	while(x < Totems.Length)
	{
		if(Totems[x] == None)
		{
			NumTotems--;
			Totems.Remove(x, 1);
		}
		else
			x++;
	}
	
	//Award experience for daredevil points
	if(
		class'RPGRules'.default.EXP_Daredevil != 0 &&
		TeamPlayerReplicationInfo(PRI) != None &&
		TeamPlayerReplicationInfo(PRI).DaredevilPoints > DaredevilPoints
	)
	{
		x = TeamPlayerReplicationInfo(PRI).DaredevilPoints - DaredevilPoints;
		Log(RPGName @ "gained" @ x @ "daredevil points!");
		
		DaredevilPoints += x;
		AwardExperience(float(x) * class'RPGRules'.default.EXP_Daredevil);
	}
}

function ServerNoteActivity()
{
	if(PlayerController(Controller) != None)
		PlayerController(Controller).LastActiveTime = Level.TimeSeconds;
}

simulated function ClientReInitMenu()
{
	if(Menu != None)
		Menu.InitFor(Self);
}

function AwardExperience(float exp)
{
	local FX_LevelUp Effect;
	local int Count;
	
	if(exp == 0)
		return;
	
	if(bGameEnded)
		return;
	
	//temporary bots level only from the team average, never from XP
	if(bTempBot)
		return;
	
	if(PlayerController(Controller) != None && Level.Game.NumPlayers < class'MutTitanRPG'.default.MinHumanPlayersForExp)
		return;
	
	if(RPGMut.GameSettings.ExpScale > 0.0)
		exp *= RPGMut.GameSettings.ExpScale; //scale xp gain
	
	Experience = FMax(0.0, Experience + exp);
	ClientNotifyExpGain(exp);
	
	if(!RPGMut.bLevelCap || RPGLevel < RPGMut.Levels.Length) //don't allow levelup when max level was reached
	{
		while(Experience >= NeededExp && Count < 10000)
		{
			Count++;
			
			RPGLevel++;
			PointsAvailable += RPGMut.PointsPerLevel;
			Experience -= float(NeededExp);
            NeededExp = RPGMut.GetRequiredXpForLevel(RPGLevel);
			
			if(Count <= RPGMut.MaxLevelupEffectStacking && Controller != None && Controller.Pawn != None)
			{
				Effect = Controller.Pawn.spawn(class'FX_LevelUp', Controller.Pawn);
				Effect.SetDrawScale(Controller.Pawn.CollisionRadius / Effect.CollisionRadius);
				Effect.Initialize();
			}
		}
		
		if(Count > 0)
		{
			if(Controller != None && Controller.Pawn != None) {
                Controller.Pawn.PlaySound(LevelUpSound, SLOT_Interact, 1.0,, 1024);
            }
		
			Level.Game.BroadCastLocalized(Self, class'LocalMessage_LevelUp', RPGLevel, PRI);
			ClientShowHint(LevelUpText);
			
			if(AIBuild != None)
				AIBuild.Build(Self);
			
			PlayerLevel.RPGLevel = RPGLevel;
			PlayerLevel.ExpNeeded = NeededExp;
		}
	}
	
	PlayerLevel.Experience = Experience;
}

simulated function ClientNotifyExpGain(float Amount)
{
	if(Interaction != None)
		Interaction.NotifyExpGain(Amount);
}

simulated function ClientShowHint(string Hint)
{
	if(Interaction != None)
		Interaction.ShowHint(Hint);
}

simulated function ClientEnableRPGMenu()
{
	local int i;

	for(i = 0; i < AllAbilities.Length; i++)
	{
		if(AllAbilities[i].bIsStat)
		{
			class'RPGMenu'.default.bStats = true;
			break;
		}
	}
	
	bClientSyncDone = true;
	if(Interaction != None)
	{
		Interaction.bMenuEnabled = true;
		Interaction.ShowHint(IntroText);
	}
}

simulated function int HasAbility(class<RPGAbility> AbilityClass, optional bool bIgnoreIfNotAllowed)
{
	local int x;
	
	for(x = 0; x < Abilities.Length; x++)
	{
		if(Abilities[x].class == AbilityClass) {
            if(Abilities[x].bAllowed || bIgnoreIfNotAllowed) {
                return Abilities[x].AbilityLevel;
            } else {
                return 0;
            }
        }
	}
	return 0;
}

simulated function RPGAbility GetOwnedAbility(class<RPGAbility> AbilityClass)
{
	local int x;
	
	for(x = 0; x < Abilities.Length; x++)
	{
		if(Abilities[x].class == AbilityClass) {
            if(Abilities[x].bAllowed) {
                return Abilities[x];
            } else {
                return None;
            }
        }
	}
	return None;
}

simulated function RPGAbility GetAbility(class<RPGAbility> AbilityClass)
{
	local int x;
	
	for(x = 0; x < AllAbilities.Length; x++)
	{
		if(AllAbilities[x].class == AbilityClass)
			return AllAbilities[x];
	}
	return None;
}

function bool ServerBuyAbility(RPGAbility Ability, optional int Amount)
{
	if(Ability.Buy(Amount))
	{
		ModifyStats();
		return true;
	}
	else
	{
		return false;
	}
}

function AddThrownWeapon(class<Weapon> WeaponClass) {
    if(!HasThrownWeapon(WeaponClass)) {
        ThrownWeapons[ThrownWeapons.Length] = WeaponClass;
    }
}

function RemoveThrownWeapon(class<Weapon> WeaponClass) {
    local int i;
    
    for(i = 0; i < ThrownWeapons.Length; i++) {
        if(ThrownWeapons[i] == WeaponClass) {
            ThrownWeapons.Remove(i, 1);
            return;
        }
    }
}

function bool HasThrownWeapon(class<Weapon> WeaponClass) {
    local int i;
    
    for(i = 0; i < ThrownWeapons.Length; i++) {
        if(ThrownWeapons[i] == WeaponClass) {
            return true;
        }
    }
    return false;
}

function AnnounceMyRole() {
    local Controller C;
    
    if(Controller.IsA('RPGBot')) {
        for(C = Level.ControllerList; C != None; C = C.NextController) {
            if(C.SameTeamAs(Controller) && C.IsA('PlayerController')) {
                RPGBot(Controller).AnnounceRole(PlayerController(C));
            }
        }
    }
}

function AnnounceBotRoles() {
    local Controller C;
    
    if(Controller.IsA('PlayerController')) {
        for(C = Level.ControllerList; C != None; C = C.NextController) {
            if(C.SameTeamAs(Controller) && C.IsA('RPGBot')) {
                RPGBot(C).AnnounceRole(PlayerController(Controller));
            }
        }
    }
}

function LogGrantState(string Stage, Pawn P)
{
	local Inventory Inv;
	local string S;
	local int Count;

	for(Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		S = S $ " " $ Inv.class.Name;
		Count++;
	}
	Log("GrantLog" @ Stage @ PRI.PlayerName @ "pawn" @ P @ "items" @ Count @ ":" @ S, 'TitanRPG');
}

function ModifyPlayer(Pawn Other)
{
	local int i;
	
	if(Level.Game.bTeamGame)
		Team = PRI.Team.TeamIndex;

	//must be emptied to avoid lifetime PDP "protection"...
	ThrownWeapons.Length = 0;

	//kills are counted per spawn, so start this spawn from zero
	SpawnKillWeapons.Length = 0;
	SpawnKillCounts.Length = 0;
	
	if(Other != Controller.Pawn)
	{
		Log("RPGReplicationInfo was told to modify a Pawn that doesn't belong to this RPRI's Controller! Pawn is " $ 
			Other.GetHumanReadableName() $ ", RPRI belongs to " $ PRI.PlayerName, 'TitanRPG');
			
		return;
	}

	//Call abilities
	bSpawnModify = true;
	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyPawn(Other);
	}
	bSpawnModify = false;

	SetupLoadout(); //single pack is granted here, several open the menu
	ApplyWeaponGrantLimit(); //after all abilities have queued their weapons
	
	if(bDebugGrantLog)
		Log("GrantLog ModifyPlayer" @ PRI.PlayerName @ "queued" @ GrantFavQueue.Length + GrantQueue.Length + GrantInvQueue.Length + GrantAbilityQueue.Length, 'TitanRPG');

	ProcessGrantQueue(); //give weapons (paced, the Timer drains the rest)

	if(bDebugGrantLog)
		LogGrantState("after grants", Other);

	if(bTeamChanged)
	{
		//respawning after team switch
        AnnounceBotRoles();
	}
	bTeamChanged = false;
	
	if(Other.SelectedItem == None) //if not possible, do this
		Other.NextItem();
}

function AddMine(ONSMineProjectile Mine)
{
	Mines[Mines.Length] = Mine;
	NumMines++;
}

function AddMonster(Monster M) {
    Monsters[Monsters.Length] = M;
    NumMonsters++;
    
    ModifyMonster(M);
}

//A dead summon stays in Monsters until its body is destroyed, so count it out
//as soon as it dies. Otherwise it eats into the summon limit.
function PruneDeadMonsters()
{
	local int x;

	x = 0;
	while(x < Monsters.Length)
	{
		if(Monsters[x] == None || Monsters[x].Health <= 0)
		{
			NumMonsters--;
			Monsters.Remove(x, 1);
		}
		else
			x++;
	}
}

function bool CanSummonMonster()
{
	PruneDeadMonsters();
	return Monsters.Length < MaxMonsters;
}

//True if this class is among the player's last Limit summons
function bool WasRecentlySummoned(class<Monster> MonsterClass, int Limit)
{
	local int x;

	if(MonsterClass == None || Limit <= 0)
		return false;

	x = RecentSummons.Length - Limit;
	if(x < 0)
		x = 0;
	while(x < RecentSummons.Length)
	{
		if(RecentSummons[x] == MonsterClass)
			return true;
		x++;
	}
	return false;
}

function NoteRecentSummon(class<Monster> MonsterClass, int Limit)
{
	if(MonsterClass == None || Limit <= 0)
		return;

	RecentSummons[RecentSummons.Length] = MonsterClass;
	while(RecentSummons.Length > Limit)
		RecentSummons.Remove(0, 1);
}

//True if one of this player's living summons is already of exactly this class
function bool HasMonsterOfClass(class<Monster> MonsterClass)
{
	local int x;

	PruneDeadMonsters();
	for(x = 0; x < Monsters.Length; x++)
	{
		if(Monsters[x].Class == MonsterClass)
			return true;
	}
	return false;
}

function ModifyMonster(Monster M) {
    local int i;
    
	for(i = 0; i < Abilities.Length; i++) {
        if(Abilities[i].bAllowed)
            Abilities[i].ModifyMonster(M, Controller.Pawn);
	}
}

function ServerKillMonsters()
{
	while(Monsters.Length > 0)
	{
		if(Monsters[0] != None)
			Monsters[0].Suicide();
		
		Monsters.Remove(0, 1);
	}
	NumMonsters = 0;
}

function AddTurret(Vehicle T)
{
	local int i;
	
	Turrets[Turrets.Length] = T;
	NumTurrets++;
	
	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyTurret(T, Controller.Pawn);
	}
}

function AddWall(RPGDestructibleWall W)
{
	local int i;

	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyWall(W, Controller.Pawn);
	}
}

function ServerDestroyTurrets()
{
	while(Turrets.Length > 0)
	{
		if(Turrets[0] != None)
		{
			if(Turrets[0].Driver != None)
				Turrets[0].KDriverLeave(true);
			
			if(Turrets[0].Controller != None && !Turrets[0].Controller.IsA('PlayerController'))
				Turrets[0].Controller.Destroy();
			
			Turrets[0].Suicide();
		}
		
		Turrets.Remove(0, 1);
	}
	NumTurrets = 0;
}

function AddTotem(RPGTotem T)
{
	local int i;
	
	Totems[Totems.Length] = T;
	NumTotems++;
	
	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyTotem(T, Controller.Pawn);
	}
}

function ServerDestroyTotems()
{
	while(Totems.Length > 0)
	{
		if(Totems[0] != None)
		{
			Totems[0].Suicide();
		}
		
		Totems.Remove(0, 1);
	}
	NumTotems = 0;
}

simulated function ClientSetName(string NewName)
{
	if(PlayerController(Controller) != None)
		PlayerController(Controller).SetName(NewName);
}

function DriverEnteredVehicle(Vehicle V, Pawn P)
{
	local int i;

	for(i = 0; i < Abilities.length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].ModifyVehicle(V);
	}
}

function DriverLeftVehicle(Vehicle V, Pawn P)
{
	local int i;
	
	for(i = 0; i < Abilities.Length; i++)
	{
		if(Abilities[i].bAllowed)
			Abilities[i].UnModifyVehicle(V);
	}
}

function ServerSwitchBuild(string NewBuild)
{
	Log(RPGName $ " switches build to " $ NewBuild, 'TitanRPG');
	RPGMut.SwitchBuild(Self, NewBuild);
}

function GameEnded()
{
	bGameEnded = true;
	ClientGameEnded();
}

simulated function ClientGameEnded()
{
	//anything to do?
}

function ServerResetData()
{
	local string OwnerID;

	Log(PRI.PlayerName $ " - RESET!", 'TitanRPG');
    
    Reset();

	OwnerID = DataObject.ID;

	DataObject.ClearConfig();
	DataObject = new(None, string(DataObject.Name)) class'RPGData';

	DataObject.ID = OwnerID;
	DataObject.LV = RPGMut.StartingLevel;
	DataObject.PA = RPGMut.StartingStatPoints + RPGMut.PointsPerLevel * (DataObject.LV - 1);
	DataObject.XN = RPGMut.GetRequiredXpForLevel(DataObject.LV);
	UpdateMasteryTier();
	
	DataObject.AA = 0;
	DataObject.AI = "";
	
	DataObject.SaveConfig();

	Level.Game.BroadCastLocalized(Self, class'LocalMessage_Reset', 0, PRI);
	Level.Game.BroadCastLocalized(Self, class'LocalMessage_LevelUp', RPGMut.StartingLevel, PRI);

	Controller.Adrenaline = 0;
	if(Controller.Pawn != None)
		Controller.Pawn.Suicide();
	
	Destroy();
}

function ServerRebuildData()
{
	local float CostLeft;
	local int LevelLoss;

	if(bAllowRebuild)
	{
		Log(PRI.PlayerName $ " - REBUILD!", 'TitanRPG');
        
        Reset();
		
		DataObject.AB.Length = 0;
		DataObject.AL.Length = 0;
		DataObject.WP.Length = 0;
		DataObject.WK.Length = 0;
		DataObject.MP.Length = 0;
		DataObject.MK.Length = 0;
		DataObject.DM.Length = 0;
		DataObject.DN.Length = 0;
		DataObject.CM.Length = 0;
		DataObject.CK.Length = 0;
		UpdateMasteryTier();
		
		CostLeft = float(RPGMut.RebuildCost);
		while(DataObject.XP < CostLeft && DataObject.LV > RPGMut.StartingLevel && LevelLoss < RPGMut.RebuildMaxLevelLoss)
		{
			CostLeft -= DataObject.XP;
			
			DataObject.LV--;
			DataObject.XP = RPGMut.GetRequiredXpForLevel(DataObject.LV);
			
			LevelLoss++;
		}
		DataObject.XP = FMax(0.0f, DataObject.XP - CostLeft);
		
		DataObject.PA = RPGMut.StartingStatPoints + RPGMut.PointsPerLevel * (DataObject.LV - 1);
		DataObject.XN = RPGMut.GetRequiredXpForLevel(DataObject.LV);
		
		DataObject.SaveConfig();
		
		Level.Game.BroadCastLocalized(Self, class'LocalMessage_Rebuild', 0, PRI);
		if(LevelLoss > 0)
			Level.Game.BroadCastLocalized(Self, class'LocalMessage_LevelUp', DataObject.LV, PRI);
		
		Controller.Adrenaline = 0;
		if(Controller.Pawn != None)
			Controller.Pawn.Suicide();
		
		Destroy();
	}
}

function SetLevel(int NewLevel)
{
	Log(PRI.PlayerName $ " - SETLEVEL" @ NewLevel $ "!", 'TitanRPG');
	
	DataObject.LV = NewLevel;
	DataObject.PA = RPGMut.StartingStatPoints + RPGMut.PointsPerLevel * (NewLevel - 1);
	DataObject.XN = RPGMut.GetRequiredXpForLevel(NewLevel);
	DataObject.XP = 0;
	DataObject.AB.Length = 0;
	DataObject.AL.Length = 0;
	DataObject.SaveConfig();
	
	Level.Game.BroadCastLocalized(Self, class'LocalMessage_LevelUp', NewLevel, PRI);
	
	Controller.Adrenaline = 0;
	if(Controller.Pawn != None)
		Controller.Pawn.Suicide();
	
	Destroy();
}

function ServerActivateArtifact(string ArtifactID)
{
	local Inventory Inv;

	if(Controller.Pawn != None)
	{
		for(Inv = Controller.Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
		{
			if(RPGArtifact(Inv) != None &&
				RPGArtifact(Inv).ArtifactID ~= ArtifactID)
			{
				RPGArtifact(Inv).Activate();
				break;
			}
		}
	}
}

function ServerCancelCombo()
{
	local xPawn P;
	local RPGComboObserver O;

	P = xPawn(Controller.Pawn);
	if(P == None || P.CurrentCombo == None)
		return;

	foreach Level.AllActors(class'RPGComboObserver', O)
	{
		if(O.ActualCombo == P.CurrentCombo)
			O.bCancelled = true;
	}
	P.CurrentCombo.Destroy();
}

function ServerGetArtifact(string ArtifactID)
{
	local Inventory Inv;
	
	if(Controller.Pawn != None)
	{
		if(
			RPGArtifact(Controller.Pawn.SelectedItem) != None &&
			RPGArtifact(Controller.Pawn.SelectedItem).ArtifactID ~= ArtifactID)
		{
			return;
		}
		
		for(Inv = Controller.Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
		{
			if(RPGArtifact(Inv) != None &&
				RPGArtifact(Inv).ArtifactID ~= ArtifactID)
			{
				Controller.Pawn.SelectedItem = Powerups(Inv);
				break;
			}
		}
	}
}

simulated function PerformWeaponSwitch(Weapon W)
{
	local Pawn Pawn;
	
	Pawn = Controller.Pawn;
	if(Pawn != None && !Pawn.IsA('Vehicle'))
	{
		if(W == None)
		{
			Log("Failed to switch weapon on client side - Weapon is NONE.", 'TitanRPG');
			return;
		}

		if(Pawn.PendingWeapon != None && Pawn.PendingWeapon.bForceSwitch)
			return;

		if(Pawn.Weapon == None)
		{
			Pawn.PendingWeapon = W;
			Pawn.ChangedWeapon();
		}
		else if(Pawn.Weapon != W || Pawn.PendingWeapon != None)
		{
			Pawn.PendingWeapon = W;
			Pawn.Weapon.PutDown();
		}
		else if(Pawn.Weapon == W)
		{
			Pawn.Weapon.Reselect();
		}
	}
}

simulated function ClientSwitchToWeapon(Weapon W)
{
	SwitchToWeapon = W;
}

function PickAIBuild()
{
	local array<string> List;

	if(AIBuild != None || AIController(Controller) == None)
		return;
	
	if(DataObject.AI == "")
	{
		List = class'RPGData'.static.GetPerObjectNames("TitanRPGAI", string(class'RPGAIBuild'.name));
		if(List.Length > 0)
		{
			DataObject.AI = List[Rand(List.Length)];
			DataObject.AA = 0;
			
			Log(PRI.PlayerName @ "has picked the AIBuild \"" $ DataObject.AI $ "\".", 'TitanRPG');
		}
		else
		{
			Warn("There are no AIBuilds defined!");
			return;
		}
	}
	
	if(DataObject.AI != "")
	{
		AIBuild = new(None, DataObject.AI) class'RPGAIBuild';
		AIBuildAction = DataObject.AA;
	}
}

function LoadData(RPGData Data)
{
	local RPGAbility Ability;
	local int x, BuyOrderIndex;

	DataObject = Data;
	RPGName = string(Data.Name);
	MergeMonsterKillEntries();
	MergeWeaponKillEntries();

	RPGLevel = DataObject.LV;
	PointsAvailable = DataObject.PA;
	Experience = DataObject.XP;
	NeededExp = DataObject.XN;
	UpdateMasteryTier();

	SummonPage = DataObject.SMP;
	LoadoutPage = DataObject.LP;
	
	Abilities.Remove(0, Abilities.Length);
	
	for(x = 0; x < DataObject.AB.Length; x++)
	{
		Ability = GetAbility(RPGMut.ResolveAbility(DataObject.AB[x]));
		if(Ability != None)
		{
			Ability.AbilityLevel = DataObject.AL[x];
			Ability.BuyOrderIndex = BuyOrderIndex++;
			Abilities[Abilities.Length] = Ability;
		}
		else
		{
			Warn("Could not find ability \"" $ DataObject.AB[x] $ "\"");
		}
	}
	
	ModifyStats();
	PickAIBuild();
}

//Temporary bots start at the level from RPGMut.GetTempBotLevel with no saved abilities,
//and use a transient data object so nothing is read from or written to their record
function LoadTempData()
{
	DataObject = new(None) class'RPGData';
	RPGName = PRI.PlayerName;

	SetTempLevel(RPGMut.GetTempBotLevel(Self));
	PickAIBuild();
}

//Moves a temporary bot to a new level and respends its stat points from scratch
function SetTempLevel(int NewLevel)
{
	local int x;

	RPGLevel = NewLevel;
	Experience = 0;
	NeededExp = RPGMut.GetRequiredXpForLevel(RPGLevel);
	PointsAvailable = RPGMut.StartingStatPoints + RPGMut.PointsPerLevel * (RPGLevel - 1);
	UpdateMasteryTier();

	for(x = 0; x < AllAbilities.Length; x++)
		AllAbilities[x].AbilityLevel = 0;
	Abilities.Remove(0, Abilities.Length);

	ModifyStats();
	if(AIBuild != None)
		AIBuild.Build(Self);

	if(PlayerLevel != None)
	{
		PlayerLevel.RPGLevel = RPGLevel;
		PlayerLevel.Experience = Experience;
		PlayerLevel.ExpNeeded = NeededExp;
	}
}

function SaveData()
{
	local int x;
	
	if(bImposter || bTempBot)
		return;
	
	Log(RPGName @ "SaveData");

	DataObject.LV = RPGLevel;
	DataObject.PA = PointsAvailable;
	DataObject.XP = Experience;
	DataObject.XN = NeededExp;

	DataObject.SMP = SummonPage;
	DataObject.LP = LoadoutPage;

	DataObject.AB.Remove(0, DataObject.AB.Length);
	DataObject.AL.Remove(0, DataObject.AL.Length);
	
	for(x = 0; x < Abilities.Length; x++)
	{
		DataObject.AB[x] = RPGMut.GetAbilityAlias(Abilities[x].class);
		DataObject.AL[x] = Abilities[x].AbilityLevel;
	}

	DataObject.AA = AIBuildAction;
	DataObject.SaveConfig();
}

simulated function ClientShowSelection(RPGArtifact A, int Page)
{
	if(Interaction != None)
		Interaction.ShowSelection(A, Page);
}

function ServerSetSummonPage(int Page)
{
	SummonPage = Page;
	SaveData();
}

function ServerSetLoadoutPage(int Page)
{
	LoadoutPage = Max(0, Page);
	SaveData();
}

//Persistent per-weapon kill count, stored in RPGData (TitanRPGPlayerData.ini)
function AddWeaponKill(class<Weapon> WeaponClass)
{
	local int i, t, Kills;
	local string Alias;
	local class<Ability_WeaponProficiency> AbilityClass;

	if(DataObject == None || bImposter || WeaponClass == None)
		return;

	//Kills only count once Weapon Proficiency has been purchased
	if(HasAbility(class'Ability_WeaponProficiency') <= 0)
		return;

	Alias = string(WeaponClass);
	for(i = 0; i < DataObject.WP.Length; i++)
	{
		if(DataObject.WP[i] ~= Alias)
			break;
	}
	if(i == DataObject.WP.Length)
	{
		DataObject.WP.Length = i + 1;
		DataObject.WK.Length = i + 1;
		DataObject.WP[i] = Alias;
	}

	DataObject.WK[i]++;
	Kills = DataObject.WK[i];

	AbilityClass = class'Ability_WeaponProficiency';
	for(t = 0; t < AbilityClass.default.MasteryTiers.Length; t++)
	{
		if(Kills != AbilityClass.default.MasteryTiers[t])
			continue;

		//first sub-tier of each main tier grants XP
		if(t % 10 == 0)
			AwardExperience(float(AbilityClass.default.MilestoneXP));
		Level.Game.BroadCastLocalized(Self, class'LocalMessage_MasteryTier', t, PRI, None, WeaponClass);
	}

	UpdateMasteryTier();
	SaveData();
}

//Persistent per-monster kill count for summoned monsters, stored in RPGData (TitanRPGPlayerData.ini)
function AddMonsterKill(class<Monster> MonsterClass)
{
	local int i, t, Kills;
	local string Alias;
	local class<Ability_MonsterProficiency> AbilityClass;

	if(DataObject == None || bImposter || MonsterClass == None)
		return;

	//Kills only count once Monster Proficiency has been purchased
	if(HasAbility(class'Ability_MonsterProficiency') <= 0)
		return;

	Alias = string(MonsterClass);
	for(i = 0; i < DataObject.MP.Length; i++)
	{
		if(DataObject.MP[i] ~= Alias)
			break;
	}
	if(i == DataObject.MP.Length)
	{
		DataObject.MP.Length = i + 1;
		DataObject.MK.Length = i + 1;
		DataObject.MP[i] = Alias;
	}

	DataObject.MK[i]++;
	Kills = DataObject.MK[i];

	AbilityClass = class'Ability_MonsterProficiency';
	for(t = 0; t < AbilityClass.default.MonsterTiers.Length; t++)
	{
		if(Kills != AbilityClass.default.MonsterTiers[t])
			continue;

		//first sub-tier of each main tier grants XP
		if(t % 10 == 0)
			AwardExperience(float(AbilityClass.default.MilestoneXP));
		Level.Game.BroadCastLocalized(Self, class'LocalMessage_MonsterTier', t, PRI, None, MonsterClass);
	}

	SaveData();
}

function int GetMonsterKills(class<Monster> MonsterClass)
{
	local int i;
	local string Alias;

	if(DataObject == None || MonsterClass == None)
		return 0;

	Alias = string(MonsterClass);
	for(i = 0; i < DataObject.MP.Length; i++)
	{
		if(DataObject.MP[i] ~= Alias)
			return DataObject.MK[i];
	}
	return 0;
}

//Folds kill entries saved under a differently cased package name (e.g. U1Pawns.X and U1pawns.X) into the first one
function MergeMonsterKillEntries()
{
	local int i, j;

	for(i = 0; i < DataObject.MP.Length; i++)
	{
		for(j = DataObject.MP.Length - 1; j > i; j--)
		{
			if(DataObject.MP[j] ~= DataObject.MP[i])
			{
				DataObject.MK[i] += DataObject.MK[j];
				DataObject.MP.Remove(j, 1);
				DataObject.MK.Remove(j, 1);
			}
		}
	}
}

//Folds weapon kill entries saved under a differently cased class name into the first one
function MergeWeaponKillEntries()
{
	local int i, j;

	for(i = 0; i < DataObject.WP.Length; i++)
	{
		for(j = DataObject.WP.Length - 1; j > i; j--)
		{
			if(DataObject.WP[j] ~= DataObject.WP[i])
			{
				DataObject.WK[i] += DataObject.WK[j];
				DataObject.WP.Remove(j, 1);
				DataObject.WK.Remove(j, 1);
			}
		}
	}
}

//Drops weapon and monster kill entries whose class no longer loads on this server
function PruneStaleProficiency()
{
	local int i;
	local bool bChanged;

	if(DataObject == None)
		return;

	for(i = DataObject.WP.Length - 1; i >= 0; i--)
	{
		if(class<Weapon>(DynamicLoadObject(DataObject.WP[i], class'Class', true)) == None)
		{
			DataObject.WP.Remove(i, 1);
			DataObject.WK.Remove(i, 1);
			bChanged = true;
		}
	}

	for(i = DataObject.MP.Length - 1; i >= 0; i--)
	{
		if(class<Monster>(DynamicLoadObject(DataObject.MP[i], class'Class', true)) == None)
		{
			DataObject.MP.Remove(i, 1);
			DataObject.MK.Remove(i, 1);
			bChanged = true;
		}
	}

	if(bChanged)
		SaveData();
}

//Records a monster class the first time a friendly monster pickup spawns it
function NoteMonsterSpawn(class<Monster> MonsterClass)
{
	local int i, n;

	if(DataObject == None || MonsterClass == None || IsDiscoveredMonster(MonsterClass))
		return;

	if(HasAbility(class'Ability_MonsterSummon') <= 0)
		return;

	for(i = 0; i < DataObject.CM.Length; i++)
	{
		if(DataObject.CM[i] == MonsterClass)
			return;
	}

	n = DataObject.CM.Length;
	DataObject.CM[n] = MonsterClass;
	DataObject.CK[n] = 0;
	SaveData();
}

function bool IsDiscoveredMonster(class<Monster> MonsterClass)
{
	local int i;

	if(DataObject == None || MonsterClass == None)
		return false;

	for(i = 0; i < DataObject.DM.Length; i++)
	{
		if(DataObject.DM[i] == MonsterClass)
			return true;
	}
	return false;
}

//Counts a kill by a summoned monster toward discovering its class
function AddMonsterCandidateKill(class<Monster> MonsterClass)
{
	local int i, Kills;

	if(DataObject == None || MonsterClass == None)
		return;

	if(HasAbility(class'Ability_MonsterSummon') <= 0)
		return;

	for(i = 0; i < DataObject.CM.Length; i++)
	{
		if(DataObject.CM[i] != MonsterClass)
			continue;

		DataObject.CK[i]++;
		Kills = DataObject.CK[i];
		if(Kills >= class'Ability_MonsterSummon'.default.DiscoverKills)
			DiscoverMonster(i);
		else
			SaveData();
		return;
	}
}

//Moves candidate i into the permanent summon list with its random cost and cooldown
function DiscoverMonster(int i)
{
	local class<Monster> MonsterClass;
	local string MonName;
	local int n;
	local Artifact_SummonMonster Artifact;

	MonsterClass = DataObject.CM[i];
	MonName = class'MonsterNameTable'.static.GetDisplayName(MonsterClass);

	DataObject.CM.Remove(i, 1);
	DataObject.CK.Remove(i, 1);

	n = DataObject.DM.Length;
	DataObject.DM[n] = MonsterClass;
	DataObject.DN[n] = MonName;
	SaveData();

	Level.Game.BroadCastLocalized(Self, class'LocalMessage_Discover', Rand(100), PRI, None, MonsterClass);

	if(Controller != None && Controller.Pawn != None)
	{
		Artifact = Artifact_SummonMonster(Controller.Pawn.FindInventoryType(class'Artifact_SummonMonster'));
		if(Artifact != None)
		{
			class'Ability_MonsterSummon'.static.FillArtifact(Artifact, Self);
			Artifact.RefreshMonsterTypes();
		}
	}
}

//Keeps the replicated kill count in sync with the weapon the pawn holds
function UpdateMasteryTier()
{
	local Weapon W;
	local string LeftAlias, RightAlias, LeftItem, RightItem;
	local string SameName, SameTitle;
	local byte SameTier;

	HeldWeaponName = "";
	HeldWeaponTitle = "";
	HeldWeaponTier = 0;
	HeldWeaponName2 = "";
	HeldWeaponTitle2 = "";
	HeldWeaponTier2 = 0;
	if(DataObject == None || Controller == None || Controller.Pawn == None)
		return;

	W = Controller.Pawn.Weapon;
	if(W == None)
		return;

	if(W.IsA('dw_DualWeapon'))
	{
		//Each gun gets its own line, read from the container's published hand data
		LeftAlias = W.GetPropertyText("LeftWeaponAlias");
		LeftItem = W.GetPropertyText("LeftWeaponItemName");
		RightAlias = W.GetPropertyText("RightWeaponAlias");
		RightItem = W.GetPropertyText("RightWeaponItemName");
		if(LeftAlias == "")
		{
			LeftAlias = RightAlias;
			LeftItem = RightItem;
			RightAlias = "";
			RightItem = "";
		}
		//Akimbo (two of the same gun): one title, from the higher tier of the two hands
		if(LeftAlias != "" && RightAlias != "" && LeftItem == RightItem)
		{
			GetGunLabel(LeftAlias, LeftItem, HeldWeaponName, HeldWeaponTitle, HeldWeaponTier);
			GetGunLabel(RightAlias, RightItem, SameName, SameTitle, SameTier);
			if(SameTier > HeldWeaponTier)
			{
				HeldWeaponTitle = SameTitle;
				HeldWeaponTier = SameTier;
			}
			return;
		}
		if(LeftAlias != "")
			GetGunLabel(LeftAlias, LeftItem, HeldWeaponName, HeldWeaponTitle, HeldWeaponTier);
		if(RightAlias != "")
			GetGunLabel(RightAlias, RightItem, HeldWeaponName2, HeldWeaponTitle2, HeldWeaponTier2);
		return;
	}

	//Class default, so modifier suffixes like "of Misfortune" are not included
	GetGunLabel(string(W.class), W.class.default.ItemName, HeldWeaponName, HeldWeaponTitle, HeldWeaponTier);
}

//Label for one gun: its display name, its tier word and its tier
function GetGunLabel(string Alias, string ItemName, out string OutName, out string OutTitle, out byte OutTier)
{
	local array<string> Titles;

	OutName = ItemName;
	OutTier = GetKillTier(GetWeaponKillsByAlias(Alias));
	if(OutTier == 0)
	{
		OutTitle = class'Ability_WeaponProficiency'.default.NoviceTitle;
		return;
	}
	Titles = class'Ability_WeaponProficiency'.default.TierTitles;
	if(OutTier <= Titles.Length)
		OutTitle = Titles[OutTier - 1];
}

//Tier from lifetime kills with one weapon, 0 = none
function int GetKillTier(int Kills)
{
	local int t, Tier;
	local array<int> Tiers;

	Tiers = class'Ability_WeaponProficiency'.default.MasteryTiers;
	for(t = 0; t < Tiers.Length; t++)
	{
		if(Kills >= Tiers[t])
			Tier = t + 1;
	}
	return Tier;
}

function int GetWeaponKills(class<Weapon> WeaponClass)
{
	if(WeaponClass == None)
		return 0;
	return GetWeaponKillsByAlias(string(WeaponClass));
}

function int GetWeaponKillsByAlias(string Alias)
{
	local int i;

	if(DataObject == None || Alias == "")
		return 0;

	for(i = 0; i < DataObject.WP.Length; i++)
	{
		if(DataObject.WP[i] ~= Alias)
			return DataObject.WK[i];
	}
	return 0;
}

//Client: asks the server for the weapon and monster proficiency lines shown on the Character tab
simulated function RequestProficiencyStats()
{
	ProficiencyEntries.Length = 0;
	if(Role == ROLE_Authority)
	{
		//listen server: the data is already local
		BuildProficiencyEntries(true);
		ClientProficiencyDone();
	}
	else
		ServerRequestProficiency();
}

function ServerRequestProficiency()
{
	BuildProficiencyEntries(false);
	ClientProficiencyDone();
}

//bDirect = store locally (listen server), otherwise send to the owning client
function BuildProficiencyEntries(bool bDirect)
{
	local int i, Kills, Tier, NextTier;
	local string Label, Title, OutName;
	local byte OutTier;
	local class<Weapon> WeaponClass;
	local class<Monster> MonsterClass;

	if(DataObject == None)
		return;

	PruneStaleProficiency();

	for(i = 0; i < DataObject.WP.Length; i++)
	{
		Kills = DataObject.WK[i];
		WeaponClass = class<Weapon>(DynamicLoadObject(DataObject.WP[i], class'Class', true));
		Label = DataObject.WP[i];
		if(WeaponClass != None && WeaponClass.default.ItemName != "")
			Label = WeaponClass.default.ItemName;

		GetGunLabel(DataObject.WP[i], Label, OutName, Title, OutTier);
		Tier = OutTier;
		NextTier = -1;
		if(Tier < class'Ability_WeaponProficiency'.default.MasteryTiers.Length)
			NextTier = class'Ability_WeaponProficiency'.default.MasteryTiers[Tier];

		EmitProficiencyEntry(bDirect, false, OutName, Title, Kills, NextTier);
	}

	for(i = 0; i < DataObject.MP.Length; i++)
	{
		Kills = DataObject.MK[i];
		MonsterClass = class<Monster>(DynamicLoadObject(DataObject.MP[i], class'Class', true));
		Label = DataObject.MP[i];
		if(MonsterClass != None)
			Label = class'MonsterNameTable'.static.GetDisplayName(MonsterClass);

		Tier = class'Ability_MonsterProficiency'.static.GetMonsterTier(Kills);
		Title = class'Ability_MonsterProficiency'.static.GetTierTitle(Tier);
		NextTier = -1;
		if(Tier < class'Ability_MonsterProficiency'.default.MonsterTiers.Length)
			NextTier = class'Ability_MonsterProficiency'.default.MonsterTiers[Tier];

		EmitProficiencyEntry(bDirect, true, Label, Title, Kills, NextTier);
	}
}

function EmitProficiencyEntry(bool bDirect, bool bMonster, string Label, string Title, int Kills, int NextTier)
{
	if(bDirect)
		AddProficiencyEntry(bMonster, Label, Title, Kills, NextTier);
	else
		ClientReceiveProficiencyEntry(bMonster, Label, Title, Kills, NextTier);
}

simulated function ClientReceiveProficiencyEntry(bool bMonster, string Label, string Title, int Kills, int NextTier)
{
	AddProficiencyEntry(bMonster, Label, Title, Kills, NextTier);
}

simulated function AddProficiencyEntry(bool bMonster, string Label, string Title, int Kills, int NextTier)
{
	local int n;
	local ProficiencyEntry E;

	E.bMonster = bMonster;
	E.LabelText = Label;
	E.TierTitle = Title;
	E.Kills = Kills;
	E.NextTier = NextTier;

	n = ProficiencyEntries.Length;
	ProficiencyEntries.Length = n + 1;
	ProficiencyEntries[n] = E;
}

simulated function ClientProficiencyDone()
{
	if(Menu != None)
		Menu.RefreshCharacterTab();
}

simulated function ClientCloseSelection()
{
	if(Interaction != None)
		Interaction.CloseSelection();
}

//Weapon loadout: the owned packs are offered on spawn. Denial's saved weapons take precedence, as they did before packs were a menu.
function SetupLoadout()
{
	if(bLoadoutPending)
	{
		bLoadoutPending = false;
		ClientCloseLoadout();
	}
	LoadoutWeapons.Length = 0;
	CurrentLoadoutPack = None;

	BuildLoadoutPacks();
	if(HasSavedWeapons() || LoadoutPacks.Length == 0)
		return;

	//bots never see the menu, so they pick a random owned pack each spawn
	if(PlayerController(Controller) == None)
	{
		FinishLoadout(LoadoutPacks[Rand(LoadoutPacks.Length)]);
		return;
	}

	if(LoadoutPacks.Length == 1)
	{
		FinishLoadout(DefaultLoadoutPack());
		return;
	}

	OpenLoadoutMenu();
}

//Packs the player owns that can be picked as a loadout, sorted by AbilityName
function BuildLoadoutPacks()
{
	local int i, m;
	local RPGAbility P;

	LoadoutPacks.Length = 0;
	for(i = 0; i < Abilities.Length; i++)
	{
		P = Abilities[i];
		if(P.bAllowed && P.AbilityLevel > 0 && P.IsLoadoutPack())
		{
			LoadoutPacks.Length = LoadoutPacks.Length + 1;
			m = LoadoutPacks.Length - 1;
			while(m > 0 && LoadoutNameBefore(P.AbilityName, LoadoutPacks[m-1].AbilityName))
			{
				LoadoutPacks[m] = LoadoutPacks[m-1];
				m--;
			}
			LoadoutPacks[m] = P;
		}
	}
}

//Case-insensitive ordering of two pack names
function bool LoadoutNameBefore(string A, string B)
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

function bool HasSavedWeapons()
{
	local int i, Q;
	local GrantWeapon GW;

	for(Q = 0; Q < 2; Q++)
	{
		for(i = 0; i < GrantQueueCount(Q); i++)
		{
			GW = GrantQueueAt(Q, i);
			if(GW.bSaved)
				return true;
		}
	}
	return false;
}

//Shows the pack menu on the client. The choice comes back through ServerSelectLoadout
function OpenLoadoutMenu()
{
	local int i;

	bLoadoutPending = true;
	ClientBeginLoadout(LoadoutPage);
	for(i = 0; i < LoadoutPacks.Length; i++)
		ClientAddLoadoutOption(LoadoutPacks[i].AbilityName);
}

//Mid-spawn: the player asks to swap weapon packs. Needs two or more packs and no Denial weapons pending.
//A menu that is already pending is sent again, since it may never have reached a client that joined midmatch
function ServerBeginLoadoutChange()
{
	if(Controller == None || Controller.Pawn == None || PlayerController(Controller) == None)
		return;
	if(bLoadoutPending)
	{
		OpenLoadoutMenu();
		return;
	}
	if(HasSavedWeapons())
		return;

	BuildLoadoutPacks();
	if(LoadoutPacks.Length < 2)
		return;

	OpenLoadoutMenu();
}

//Called by a client once its interaction is linked: sends a pending spawn menu that it missed
function ServerReopenLoadout()
{
	if(bLoadoutPending && PlayerController(Controller) != None)
		OpenLoadoutMenu();
}


//The last pack chosen if it is still offered, otherwise the first offered pack
function RPGAbility DefaultLoadoutPack()
{
	local int i;

	for(i = 0; i < LoadoutPacks.Length; i++)
	{
		if(LoadoutPacks[i] == LastLoadoutPack)
			return LastLoadoutPack;
	}
	return LoadoutPacks[0];
}

function FinishLoadout(RPGAbility P)
{
	LastLoadoutPack = P;
	CurrentLoadoutPack = P;
	if(Controller.Pawn == None)
		return;

	P.GrantLoadoutWeapons();
	ApplyWeaponGrantLimit();
	ProcessGrantQueue();
}

function ServerSelectLoadout(int Index)
{
	if(!bLoadoutPending || Index < 0 || Index >= LoadoutPacks.Length)
		return;

	bLoadoutPending = false;
	if(LoadoutPacks[Index] == CurrentLoadoutPack)
		return;

	ClearLoadoutWeapons(LoadoutPacks[Index]);
	FinishLoadout(LoadoutPacks[Index]);
}

//Escape keeps the current pack during a mid-spawn change. On spawn, it grants the default pack
function ServerCloseLoadout()
{
	if(!bLoadoutPending)
		return;

	bLoadoutPending = false;
	if(CurrentLoadoutPack == None)
		FinishLoadout(DefaultLoadoutPack());
}

//Queues a weapon granted by the current pack. Weapons it spawns are recorded in GrantQueuedWeapon
function QueueLoadoutWeapon(class<Weapon> WeaponClass)
{
	QueueWeapon(WeaponClass, None, 0, 0, 0, false, false, 0, true);
}

//Overridden form of a weapon class, which is what QueueWeapon and spawned weapons use
function class<Weapon> OverriddenWeaponClass(class<Weapon> WeaponClass)
{
	return class<Weapon>(DynamicLoadObject(RPGMut.GetInventoryClassOverride(string(WeaponClass)), class'Class'));
}

//Removes the current pack's weapons before NewPack's are granted. Only weapons the pack spawned are removed,
//so a weapon the player owned from elsewhere is kept. A weapon NewPack also grants is kept, with its ammo.
function ClearLoadoutWeapons(RPGAbility NewPack)
{
	local int i, Q, n;
	local GrantWeapon GW;
	local Weapon W;
	local array<Weapon> Doomed, Kept;

	for(Q = 0; Q < 2; Q++)
	{
		for(i = GrantQueueCount(Q) - 1; i >= 0; i--)
		{
			GW = GrantQueueAt(Q, i);
			if(GW.bLoadout && !GW.bSaved)
				GrantQueueRemove(Q, i);
		}
	}

	for(i = 0; i < LoadoutWeapons.Length; i++)
	{
		W = LoadoutWeapons[i];
		if(W == None)
			continue; //destroyed or dropped already
		if(NewPack != None && NewPack.GrantsLoadoutWeapon(W.Class))
			Kept[Kept.Length] = W;
		else
			Doomed[Doomed.Length] = W;
	}

	LoadoutWeapons.Length = 0;
	for(i = 0; i < Kept.Length; i++)
		LoadoutWeapons[i] = Kept[i];

	if(Controller.Pawn != None)
	{
		for(n = 0; n < Doomed.Length; n++)
		{
			Controller.Pawn.DeleteInventory(Doomed[n]);
			Doomed[n].Destroy();
		}

		if(Controller.Pawn.Weapon == None)
			Controller.SwitchToBestWeapon();
	}
}


simulated function ClientBeginLoadout(int Page)
{
	if(Interaction != None)
		Interaction.BeginLoadout(Page);
}

simulated function ClientAddLoadoutOption(string OptionName)
{
	if(Interaction != None)
		Interaction.AddLoadoutOption(OptionName);
}

simulated function ClientCloseLoadout()
{
	if(Interaction != None)
		Interaction.CloseLoadout();
}

function AddFavorite(class<Weapon> WeaponClass, class<RPGWeaponModifier> ModifierClass)
{
	local FavoriteWeapon FW;
	local int i;
	
	for(i = 0; i < FavoriteWeapons.Length; i++) {
		if(FavoriteWeapons[i].WeaponClass == WeaponClass) {
			FavoriteWeapons[i].ModifierClass = ModifierClass;
			return;
		}
	}
	
	FW.WeaponClass = WeaponClass;
	FW.ModifierClass = ModifierClass;
	FavoriteWeapons[FavoriteWeapons.Length] = FW;
}

function RemoveFavorite(class<Weapon> WeaponClass)
{
	local int i;
	
	for(i = 0; i < FavoriteWeapons.Length; i++) {
		if(FavoriteWeapons[i].WeaponClass == WeaponClass) {
			FavoriteWeapons.Remove(i, 1);
			return;
		}
	}
}

function ServerFavoriteWeapon()
{
	local RPGWeaponModifier WM;
	
	if(Controller == None || Controller.Pawn == None)
		return;
	
	WM = class'RPGWeaponModifier'.static.GetFor(Controller.Pawn.Weapon);
	if(WM != None)
	{
        /*
		if(RW.bFavorite)
		{
			if(Controller.IsA('PlayerController'))
				PlayerController(Controller).ClientMessage(
					"Removed favorite:" @ RW.ModifiedWeapon.class @ "/" @ RW.class);
			RemoveFavorite(WM.Weapon.class);
			TODO RW.bFavorite = false;
		}
		else
		{
			if(Controller.IsA('PlayerController'))
				PlayerController(Controller).ClientMessage(
					"Added favorite:" @ RW.ModifiedWeapon.class @ "/" @ RW.class);

			AddFavorite(WM.Weapon.class, WM.class);
			TODO RW.bFavorite = true;
		}
        */
        //TODO rewrite
	}
}

simulated function bool HasAmmoAbility()
{
	return HasAbility(class'Ability_MaxAmmo') > 0
		|| HasAbility(class'Ability_Ammo') > 0
		|| HasAbility(class'Ability_AmmoRegen') > 0;
}

//Ammo classes with a stock MaxAmmo under 5 are superweapon ammo, except those listed in ExtraMaxAmmoClasses
simulated function bool IsConvertibleAmmo(class<Ammunition> AC)
{
	local int i;

	if(AC == None)
		return false;
	if(AC.default.MaxAmmo >= 5)
		return true;
	for(i = 0; i < ExtraMaxAmmoClasses.Length; i++)
	{
		if(ExtraMaxAmmoClasses[i] ~= string(AC.Name))
			return true;
	}
	return false;
}

simulated function bool CanConvertWeapon(Weapon W)
{
	local int m;
	local bool bAnyAmmo;
	local class<Ammunition> AC;

	if(W == None || !W.bNoAmmoInstances)
		return false;

	for(m = 0; m < 2; m++) {
		AC = class'Util'.static.ResolveWeaponAmmoClass(W, m);
		if(AC == None)
			continue;
		if(!IsConvertibleAmmo(AC))
			return false;
		bAnyAmmo = true;
	}
	return bAnyAmmo;
}

//server only: moves the weapon's ammo from AmmoCharge[] into owned instances
function ConvertWeaponAmmo(Weapon W, Pawn P)
{
	local int m;
	local int Kept[2];
	local class<Ammunition> AC[2];
	local Ammunition Inst;

	if(Role != ROLE_Authority || P == None || !HasAmmoAbility() || !CanConvertWeapon(W))
		return;

	for(m = 0; m < 2; m++) {
		AC[m] = class'Util'.static.ResolveWeaponAmmoClass(W, m);
		Kept[m] = W.AmmoCharge[m];
		if(AC[m] != None) {
			Inst = Ammunition(P.FindInventoryType(AC[m]));
			if(Inst != None && Inst.AmmoAmount > Kept[m])
				Kept[m] = Inst.AmmoAmount;
		}
	}

	W.Instigator = P;
	W.bNoAmmoInstances = false;

	//GiveAmmo must run for mode 1 even when it shares mode 0's class, or Ammo[1] stays None and altfire breaks
	for(m = 0; m < 2; m++) {
		if(AC[m] == None)
			continue;
		W.GiveAmmo(m, None, true);
		if(m == 1 && AC[1] == AC[0])
			continue;
		Inst = Ammunition(P.FindInventoryType(AC[m]));
		if(Inst != None)
			Inst.AmmoAmount = Kept[m];
	}
}

//server only: lets a grant's ammo survive until the next sweep resets the cap
function RaiseAmmoCap(Weapon W, int Mode, int Amount)
{
	local class<Ammunition> AC;
	local Ammunition Inst;

	if(Role != ROLE_Authority || Controller == None || Controller.Pawn == None)
		return;

	AC = class'Util'.static.ResolveWeaponAmmoClass(W, Mode);
	if(AC == None || !IsConvertibleAmmo(AC))
		return;

	Inst = Ammunition(Controller.Pawn.FindInventoryType(AC));
	if(Inst != None && Inst.MaxAmmo < Amount)
		Inst.MaxAmmo = Amount;
}

//the owner's cap for an ammo class: stock MaxAmmo raised by Max Ammo's level
simulated function int GetOwnerAmmoMax(class<Ammunition> AC)
{
	local Ability_MaxAmmo MaxAb;
	local float Factor;

	MaxAb = Ability_MaxAmmo(GetOwnedAbility(class'Ability_MaxAmmo'));
	Factor = 1.0;
	if(MaxAb != None)
		Factor = 1.0 + MaxAb.AbilityLevel * MaxAb.BonusPerLevel;

	return int(float(AC.default.MaxAmmo) * Factor);
}

//client only: re-points the weapon at the owner's replicated ammo instances. Stock GiveAmmo only
//links them on the server, so without this HasAmmo() is false and mousewheel cycling skips every weapon
simulated function LinkClientWeaponAmmo(Weapon W, Pawn P)
{
	local int m;
	local class<Ammunition> AC;

	W.Instigator = P;
	for(m = 0; m < 2; m++) {
		AC = class'Util'.static.ResolveWeaponAmmoClass(W, m);
		if(AC != None && P.FindInventoryType(AC) != None)
			W.GiveAmmo(m, None, false);
	}
}

simulated function SweepOwnedAmmo()
{
	local Pawn P;
	local Inventory Inv;
	local Ammunition A;
	local int MaxAmmo;

	if(Controller == None || Controller.Pawn == None || !HasAmmoAbility())
		return;

	P = Controller.Pawn;
	for(Inv = P.Inventory; Inv != None; Inv = Inv.Inventory) {
		if(Weapon(Inv) != None) {
			if(Role == ROLE_Authority) {
				if(CanConvertWeapon(Weapon(Inv)))
					ConvertWeaponAmmo(Weapon(Inv), P);
			} else {
				if(CanConvertWeapon(Weapon(Inv)))
					Weapon(Inv).bNoAmmoInstances = false;
				if(!Weapon(Inv).bNoAmmoInstances)
					LinkClientWeaponAmmo(Weapon(Inv), P);
			}
		} else {
			A = Ammunition(Inv);
			if(A != None && IsConvertibleAmmo(A.class)) {
				MaxAmmo = GetOwnerAmmoMax(A.class);
				if(A.MaxAmmo != MaxAmmo) {
					if(bDebugAmmoLog)
						Log("RPGAmmoDebug:" @ Controller.PlayerReplicationInfo.PlayerName @ A @ "MaxAmmo" @ A.MaxAmmo @ "->" @ MaxAmmo);
					A.MaxAmmo = MaxAmmo;
				}
			}
		}
	}
}

//grant queued weapons
function GrantQueuedWeapon(GrantWeapon GW) {
    local RPGWeaponModifier WM;
    local Weapon W;

    //FIX (DMN weapons): if the player already owns a weapon of this class,
    //attach the modifier to the EXISTING weapon instead of spawning a copy.
    //DMN's custom GiveTo() destroys copies of weapons you already own, which
    //would destroy the freshly attached modifier with it.
    W = Weapon(Controller.Pawn.FindInventoryType(GW.WeaponClass));
    if(W != None) {
        if(GW.ModifierClass != None) {
            W.Instigator = Controller.Pawn;
            WM = GW.ModifierClass.static.Modify(W, GW.Modifier, true);
        }
        return;
    }

    W = Controller.Pawn.Spawn(GW.WeaponClass);
    if(W != None) {
        if(GW.ModifierClass == None && !GW.bForce) {
            GW.ModifierClass = RPGMut.GetRandomWeaponModifier(
                GW.WeaponClass, Controller.Pawn);
            
            GW.Modifier = -100;
        }
    
        if(GW.ModifierClass != None) {
            //FIX (custom weapons): a freshly spawned weapon has no
            //Instigator/Owner yet - set it so Modify() can attach properly
            W.Instigator = Controller.Pawn;
            WM = GW.ModifierClass.static.Modify(W, GW.Modifier, GW.bForce || RPGMut.GameSettings.bNoUnidentified);
        }
    
        //W.GiveTo(Controller.Pawn);
        class'Util'.static.ForceGiveTo(Controller.Pawn, W);
        //only weapons spawned here are the loadout's; a weapon the player already owned is attached to above and kept on swap
        if(GW.bLoadout && W != None && W.Owner == Controller.Pawn)
            LoadoutWeapons[LoadoutWeapons.Length] = W;
        ConvertWeaponAmmo(W, Controller.Pawn);
        W.FillToInitialAmmo();
        
        if(GW.Ammo[0] > 0) {
            RaiseAmmoCap(W, 0, GW.Ammo[0]);
            class'Util'.static.SetWeaponAmmo(W, 0, GW.Ammo[0]);
        }
        
        if(GW.Ammo[1] > 0 && W.GetAmmoClass(1) != W.GetAmmoClass(0)) {
            RaiseAmmoCap(W, 1, GW.Ammo[1]);
            class'Util'.static.SetWeaponAmmo(W, 1, GW.Ammo[1]);
        }
    }
}

function ProcessGrantQueue()
{
	local int WBudget, ABudget;
	local Pawn P;

	if(Controller.Pawn != None)
	{
		//weapons and artifacts each get their own per-call budget, favorites first
		WBudget = GetWeaponGrantFrequency();
		if(WBudget <= 0)
			WBudget = GrantFavQueue.Length + GrantQueue.Length;

		while(WBudget > 0 && GrantFavQueue.Length > 0)
		{
			GrantQueuedWeapon(GrantFavQueue[0]);
			GrantFavQueue.Remove(0, 1);
			WBudget--;
		}

		while(WBudget > 0 && GrantQueue.Length > 0)
		{
			GrantQueuedWeapon(GrantQueue[0]);
			GrantQueue.Remove(0, 1);
			WBudget--;
		}

		ABudget = GetArtifactGrantFrequency();
		if(ABudget <= 0)
			ABudget = GrantInvQueue.Length + GrantAbilityQueue.Length;

		//artifacts go to the driver when the controller is in a vehicle, like ModifyPawn does
		P = Controller.Pawn;
		if(Vehicle(P) != None)
			P = Vehicle(P).Driver;

		while(ABudget > 0 && P != None && (GrantInvQueue.Length > 0 || GrantAbilityQueue.Length > 0))
		{
			if(GrantInvQueue.Length > 0)
			{
				class'Util'.static.GiveInventory(P, GrantInvQueue[0]);
				GrantInvQueue.Remove(0, 1);
			}
			else
			{
				if(GrantAbilityQueue[0] != None)
					GrantAbilityQueue[0].GrantArtifact(P);
				GrantAbilityQueue.Remove(0, 1);
			}
			ABudget--;
		}
	}
}

//Add an ability whose artifacts are granted under the artifact budget
function QueueAbilityArtifact(RPGAbility Ability)
{
	local int i;

	if(Ability == None)
		return;
	for(i = 0; i < GrantAbilityQueue.Length; i++)
	{
		if(GrantAbilityQueue[i] == Ability)
			return;
	}
	GrantAbilityQueue[GrantAbilityQueue.Length] = Ability;
}

//Add a non-weapon item (artifact) to the paced grant queue
function QueueInventory(class<Inventory> InventoryClass)
{
	local int i;

	if(InventoryClass == None)
		return;
	for(i = 0; i < GrantInvQueue.Length; i++)
	{
		if(GrantInvQueue[i] == InventoryClass)
			return;
	}
	GrantInvQueue[GrantInvQueue.Length] = InventoryClass;
}

//Denial's saved weapons replace configability grants for this spawn. The remaining weapons
//are then capped at WeaponGrantLimit (0 = unlimited). The default Assault Rifle and Shield Gun
//never count toward the cap.
function ApplyWeaponGrantLimit()
{
	local int Q, i, Limit, Counted, WQ, WI;
	local bool bHasSaved;
	local GrantWeapon GW;

	if(RPGMut == None)
		return;

	bHasSaved = false;
	for(Q = 0; Q < 2; Q++)
	{
		for(i = 0; i < GrantQueueCount(Q); i++)
		{
			GW = GrantQueueAt(Q, i);
			if(GW.bSaved)
				bHasSaved = true;
		}
	}

	if(bHasSaved)
	{
		for(Q = 0; Q < 2; Q++)
		{
			for(i = GrantQueueCount(Q) - 1; i >= 0; i--)
			{
				GW = GrantQueueAt(Q, i);
				if(!GW.bSaved)
					GrantQueueRemove(Q, i);
			}
		}
	}

	Limit = RPGMut.WeaponGrantLimit;
	if(Limit <= 0)
		return;

	Counted = CountLimitedWeapons();
	while(Counted > Limit && FindWeaponToDrop(bHasSaved, WQ, WI))
	{
		GrantQueueRemove(WQ, WI);
		Counted--;
	}
}

function bool IsLimitedWeapon(class<Weapon> WeaponClass)
{
	return !ClassIsChildOf(WeaponClass, class'XWeapons.AssaultRifle') && !ClassIsChildOf(WeaponClass, class'XWeapons.ShieldGun');
}

function int CountLimitedWeapons()
{
	local int Q, i, n;
	local GrantWeapon GW;

	n = 0;
	for(Q = 0; Q < 2; Q++)
	{
		for(i = 0; i < GrantQueueCount(Q); i++)
		{
			GW = GrantQueueAt(Q, i);
			if(IsLimitedWeapon(GW.WeaponClass))
				n++;
		}
	}
	return n;
}

//saved mode drops the entry with the fewest kills; otherwise a uniformly random limited entry
function bool FindWeaponToDrop(bool bSavedMode, out int WQ, out int WI)
{
	local int Q, i, Seen, BestKills;
	local bool bFound, bPick;
	local GrantWeapon GW;

	bFound = false;
	Seen = 0;
	for(Q = 0; Q < 2; Q++)
	{
		for(i = 0; i < GrantQueueCount(Q); i++)
		{
			GW = GrantQueueAt(Q, i);
			if(!IsLimitedWeapon(GW.WeaponClass))
				continue;

			Seen++;
			if(bSavedMode)
				bPick = !bFound || GW.SavedKills < BestKills;
			else
				bPick = Rand(Seen) == 0; //reservoir sampling

			if(bPick)
			{
				bFound = true;
				BestKills = GW.SavedKills;
				WQ = Q;
				WI = i;
			}
		}
	}
	return bFound;
}

function int GrantQueueCount(int Q)
{
	if(Q == 0)
		return GrantFavQueue.Length;
	return GrantQueue.Length;
}

function GrantWeapon GrantQueueAt(int Q, int i)
{
	if(Q == 0)
		return GrantFavQueue[i];
	return GrantQueue[i];
}

function GrantQueueRemove(int Q, int i)
{
	if(Q == 0)
		GrantFavQueue.Remove(i, 1);
	else
		GrantQueue.Remove(i, 1);
}

//Record a kill with a weapon this spawn, for ranking Denial's saved weapons
function AddSpawnKill(class<Weapon> WeaponClass)
{
	local int i;

	if(WeaponClass == None)
		return;
	for(i = 0; i < SpawnKillWeapons.Length; i++)
	{
		if(SpawnKillWeapons[i] == WeaponClass)
		{
			SpawnKillCounts[i]++;
			return;
		}
	}
	SpawnKillWeapons.Length = i + 1;
	SpawnKillCounts.Length = i + 1;
	SpawnKillWeapons[i] = WeaponClass;
	SpawnKillCounts[i] = 1;
}

function int GetSpawnKills(class<Weapon> WeaponClass)
{
	local int i;

	for(i = 0; i < SpawnKillWeapons.Length; i++)
	{
		if(SpawnKillWeapons[i] == WeaponClass)
			return SpawnKillCounts[i];
	}
	return 0;
}

function int GetWeaponGrantFrequency()
{
	if(RPGMut == None)
		return 0;
	return RPGMut.WeaponGrantFrequency;
}

function int GetArtifactGrantFrequency()
{
	if(RPGMut == None)
		return 0;
	return RPGMut.ArtifactGrantFrequency;
}

//Add to weapon grant queue
function QueueWeapon(class<Weapon> WeaponClass, class<RPGWeaponModifier> ModifierClass, int Modifier, optional int Ammo1, optional int Ammo2, optional bool bForce, optional bool bSaved, optional int SavedKills, optional bool bLoadout)
{
	local int i;
	local GrantWeapon GW;
    
    WeaponClass = class<Weapon>(DynamicLoadObject(
        RPGMut.GetInventoryClassOverride(string(WeaponClass)), class'Class'));
    
    for(i = 0; i < Abilities.Length; i++) {
        if(Abilities[i].bAllowed) {
            if(!bForce) {
                if(!Abilities[i].ModifyGrantedWeapon(WeaponClass, ModifierClass, Modifier)) {
                    return; //not granted
                }
            }
            
            Abilities[i].ModifyGrantedWeaponAmmo(WeaponClass, Ammo1, Ammo2);
        }
    }

	GW.WeaponClass = WeaponClass;
	GW.ModifierClass = ModifierClass;
	GW.Modifier = Modifier;
	GW.Ammo[0] = Ammo1;
	GW.Ammo[1] = Ammo2;
    GW.bForce = bForce;
    GW.bSaved = bSaved;
    GW.SavedKills = SavedKills;
    GW.bLoadout = bLoadout;

    //saved (Denial) weapons are unique per life, so they skip the dedup below
    if(bSaved) {
        if(IsFavorite(WeaponClass, ModifierClass))
            GrantFavQueue[GrantFavQueue.Length] = GW;
        else
            GrantQueue[GrantQueue.Length] = GW;
        return;
    }
    
    //FIX (Medic/DMN weapons): dedup by WeaponClass when the new entry has no
    //modifier. On death ScoreKill queues (SMG, Medic, 8); on respawn the
    //spawn ability queues (SMG, None, 0). The plain entry must NOT clobber
    //or duplicate the modified one - prefer the entry WITH a modifier.
    if(ModifierClass == None && !bForce) {
        for(i = 0; i < GrantQueue.Length; i++) {
            if(GrantQueue[i].WeaponClass == GW.WeaponClass) {
                if(GrantQueue[i].ModifierClass == None) {
                    //Both plain - keep the higher ammo/modifier
                    if(GW.Modifier > GrantQueue[i].Modifier)
                        GrantQueue[i].Modifier = GW.Modifier;
                    if(GW.Ammo[0] == -1 || GW.Ammo[0] > GrantQueue[i].Ammo[0])
                        GrantQueue[i].Ammo[0] = GW.Ammo[0];
                    if(GW.Ammo[1] == -1 || GW.Ammo[1] > GrantQueue[i].Ammo[1])
                        GrantQueue[i].Ammo[1] = GW.Ammo[1];
                }
                //Else: existing entry has a modifier - keep it, discard plain
                return;
            }
        }
    }
    
	if(IsFavorite(WeaponClass, ModifierClass)) {
        if(!bForce) {
            for(i = 0; i < GrantFavQueue.Length; i++) {
                if(
                    GrantFavQueue[i].WeaponClass == GW.WeaponClass &&
                    GrantFavQueue[i].ModifierClass == GW.ModifierClass
                ) {
                    //override in queue weapon if this modifier is higher, otherwise discard
                    if(GW.Modifier > GrantFavQueue[i].Modifier) {
                        GrantFavQueue[i].Modifier = GW.Modifier;
                    }
                    
                    if(GW.Ammo[0] == -1 || GW.Ammo[0] > GrantFavQueue[i].Ammo[0]) {
                        GrantFavQueue[i].Ammo[0] = GW.Ammo[0];
                    }

                    if(GW.Ammo[1] == -1 || GW.Ammo[1] > GrantFavQueue[i].Ammo[1]) {
                        GrantFavQueue[i].Ammo[1] = GW.Ammo[1];
                    }
                    
                    return;
                }
            }
        }
		
		GrantFavQueue[GrantFavQueue.Length] = GW;
	} else {
        if(!bForce) {
            for(i = 0; i < GrantQueue.Length; i++) {
                if(
                    GrantQueue[i].WeaponClass == GW.WeaponClass &&
                    GrantQueue[i].ModifierClass == GW.ModifierClass
                ) {
                    //override in queue weapon if this modifier is higher, otherwise discard
                    if(GW.Modifier > GrantQueue[i].Modifier) {
                        GrantQueue[i].Modifier = GW.Modifier;
                    }
                
                    if(GW.Ammo[0] == -1 || GW.Ammo[0] > GrantQueue[i].Ammo[0]) {
                        GrantQueue[i].Ammo[0] = GW.Ammo[0];
                    }

                    if(GW.Ammo[1] == -1 || GW.Ammo[1] > GrantQueue[i].Ammo[1]) {
                        GrantQueue[i].Ammo[1] = GW.Ammo[1];
                    }

                    return;
                }
            }
        }
		
		GrantQueue[GrantQueue.Length] = GW;
	}
}

//Find out whether a Weapon/Modifier combination is a favorite
function bool IsFavorite(class<Weapon> WeaponClass, class<RPGWeaponModifier> ModifierClass)
{
	local int i;
	
	for(i = 0; i < FavoriteWeapons.Length; i++)
	{
		if(
			WeaponClass == FavoriteWeapons[i].WeaponClass &&
			ModifierClass == FavoriteWeapons[i].ModifierClass
		)
		{
			return true;
		}
	}
	return false;
}

simulated function ProcessProjectileMods() {
    local Projectile Proj, Closest;
    local float Dist, ClosestDist, Multiplier;
    local ProjectileMod Mod;
    local int i;

    i = 0;
    while(i < ModifyProjectiles.Length) {
        Mod = ModifyProjectiles[i];
        Closest = None;

        foreach CollidingActors(class'Projectile', Proj, PROJ_SEARCH_RADIUS, Mod.Location) {
            if(Proj.Tag != Mod.Flag && Proj.class == Mod.Type && Proj.Instigator == Mod.Instigator) {
                Dist = VSize(Proj.Location - Mod.Location);
                if(Closest == None || Dist < ClosestDist) {
                    Closest = Proj;
                    ClosestDist = Dist;
                }
            }
        }
        
        if(Closest != None) {
            ModifyProjectiles.Remove(i, 1);
            
            Multiplier = Mod.Vel / VSize(Closest.Velocity);
            //Log("Match (" $ (Mod.NumTicks + 1) $ ", " $ ClosestDist $ "):" @ Closest @ "*" @ Multiplier);
            
            Closest.Tag = Mod.Flag;
            Closest.SetLocation(Mod.Location); //TODO: interpolate?
            class'Util'.static.ModifyProjectileSpeed(Closest, Multiplier, Mod.Flag, Mod.FXClass);
        } else if(Mod.NumTicks >= 3) {
            ModifyProjectiles.Remove(i, 1);
            //Log("No match for:" @ Mod.Location @ Mod.Type @ Mod.Instigator);
        } else {
            ModifyProjectiles[i].NumTicks++;
            i++;
        }
    }
}

simulated function ClientSyncProjectile(vector Location, class<Projectile> Type, Pawn Instigator, float Vel, name Flag, class<Emitter> FXClass) {
    local ProjectileMod Mod;
    
    //Log("ClientSyncProjectile" @ Location @ Type @ Instigator);
    
    if(Role < ROLE_Authority) {
        Mod.NumTicks = 0;
        Mod.Location = Location;
        Mod.Type = Type;
        Mod.Instigator = Instigator;
        
        Mod.Vel = Vel;
        Mod.Flag = Flag;
        Mod.FXClass = FXClass;
        
        ModifyProjectiles[ModifyProjectiles.Length] = Mod;
    }
}

defaultproperties
{
	ExtraMaxAmmoClasses(0)="RFRemoteChargeAmmo"
	HealingExpMultiplier=0 //gotten from RPGRules

	LevelUpSound=Sound'TitanRPG_DorianV1.SoundEffects.LevelUp'

	bAlwaysRelevant=True
	bOnlyRelevantToOwner=False
	NetUpdateFrequency=4.000000
	RemoteRole=ROLE_SimulatedProxy
	GameRestartingText="Sorry, you cannot perform the desired action once the endgame voting has begun."
	ImposterText="Sorry, your name is already used on this server.|This is a roleplaying game server and every character has a unique name.||Please choose a different name and come back."
	LevelUpText="You have leveled up!|Head to the TitanRPG menu (press L) to buy new abilities."
	IntroText="Press L to open the TitanRPG menu."
}
