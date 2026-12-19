class MutTitanRPG extends Mutator
	config(TitanRPG);

//Import resources
#exec OBJ LOAD FILE=Resources/TitanRPG_rc.u PACKAGE=TitanRPG_DorianV1

//Saving
var config array<string> IgnoreNameTag;
var config int SaveDuringGameInterval;
var float NextSaveTime;

//General
var string PackageName;
var RPGRules Rules;

var config string CustomVersion;
var config bool bAllowCheats;
var config int StartingLevel, StartingStatPoints;
var config int PointsPerLevel;
var config int MinHumanPlayersForExp;
var config array<int> Levels;
var config bool bLevelCap; //can't reach more levels than defined in the array above
var config int MaxLevelReqExpPerLevel; //if bLevelCap is False, each level beyond the limit will require this much more experience in order to advance
var config float LevelDiffExpGainDiv; //divisor to extra experience from defeating someone of higher level (a value of 1 results in level difference squared EXP)
var config int MaxLevelupEffectStacking;
var config array<class<RPGAbility> > Abilities;
var config array<class<RPGAbility> > Stats;
var config array<class<RPGArtifact> > Artifacts; //artifacts that are displayed in the HUD

var localized string SecondTextSingular, SecondTextPlural;

var config array<class<RPGArtifact> > DefaultArtifacts; //artifacts that players spawn with
var config array<class<Combo> > Combos; //additional combos to enable for players

var config array<class<Weapon> > DisallowModifiersFor; //these weapons can not be modified

//Invasion
var config bool bAutoAdjustInvasionLevel; //auto adjust invasion monsters' level based on lowest living player
var config float InvasionAutoAdjustFactorMin; //lowest factor a spawned Invasion monster can roll; affects how dramatically it increases in level per player level
var config float InvasionAutoAdjustFactorMax; //highest factor a spawned Invasion monster can roll (each monster rolls between Min and Max)
var int InvasionPlayerLevel; //player level used for auto adjustment, cached in Timer (0 = no adjustment)
var config float MaxInvasionDamageAdjustment; //hard cap on each monster's damage adjustment - monsters can never become undamageable at very high player levels/waves (0 = no cap)
var config bool bAverageAllPlayerLevels; //if True, bAutoAdjustInvasionLevel uses the average level of all players instead of the lowest
var config bool bDebugLog; //logs spectator tier-table sync (spawn, request, receive); off by default
var config bool bShowMonsterLevel; //shows a floating label above Invasion monsters with their name and RPG level
var config bool bFakeBotLevels; //if True, half of the bots are temporary (not saved, level follows their team's humans); if False, all bots are normal
var config int WeaponGrantFrequency; //queued weapons granted per second on respawn (0 = all at once)
var config int WeaponGrantLimit; //max weapon configability/Denial grants per spawn, excluding the default AR and Shield Gun (0 = unlimited)
var config int ArtifactGrantFrequency; //queued artifacts granted per second on respawn (0 = all at once)

//OLTeamGames support
var bool bOLTeamGames;

//Game-type specific settings
var RPGGameSettings GameSettings;

//Rebuild instead of Reset
var config bool bAllowRebuild;
var config int RebuildCost;
var config int RebuildMaxLevelLoss;

//Modifiers
//var config float WeaponModifierChance; //moved to RPGGameSettings
struct WeaponModifier
{
	var class<RPGWeaponModifier> ModifierClass;
	var int Chance;
};

var config array<WeaponModifier> WeaponModifiers;
var int TotalModifierChance;

//Stuff
//names, not classes: an unloaded or unqualified class name in an ini array silently becomes None
var config array<string> SuperAmmoClasses;
var array<class<Ammunition> > SuperAmmoList; //resolved from SuperAmmoClasses at start

var config int MaxMonsters; //minimum MaxMonsters per player...
var config bool bMonstersDie; //if True, all monsters summoned by a player die when the player dies
var config int MonsterLifetimeMinutes; //summoned monsters die of old age after this many minutes (0 = never)

var config int MaxTurrets; //minimum MaxTurrets per player...
var config bool bTurretsDie; //if True, all turrets built by a player die when the player dies

var config int MaxTotems; //minimum MaxTotems per player...
var config bool bTotemsDie; //if True, all totems built by a player die when the player dies

var config int MaxMines; //minimum MaxMines per player...

//admin commands
var config array<String> AdminGUID;

//INIT stuff
var bool bGameStarted;

//Instance
static final function MutTitanRPG Instance(LevelInfo Level)
{
	local Mutator Mut;
	
	if(Level.Game != None)
	{
		for(Mut = Level.Game.BaseMutator; Mut != None; Mut = Mut.NextMutator)
		{
			if(Mut.IsA('MutTitanRPG'))
				return MutTitanRPG(Mut);
		}
	}
	return None;
}

//returns true if the specified ammo belongs to a weapon that we consider a superweapon
final function bool IsSuperWeaponAmmo(class<Ammunition> AmmoClass)
{
	return (AmmoClass.default.MaxAmmo < 5 || class'Util'.static.InArray(AmmoClass, SuperAmmoList) >= 0);
}

//"Package.Class" resolves directly; a bare "Class" is matched against loaded ammo classes
final function ResolveSuperAmmoClasses()
{
	local int i;
	local string Name;
	local class C;
	local class<Ammunition> AC;

	SuperAmmoList.Length = 0;
	for(i = 0; i < SuperAmmoClasses.Length; i++) {
		Name = SuperAmmoClasses[i];
		AC = None;
		if(InStr(Name, ".") >= 0)
			AC = class<Ammunition>(DynamicLoadObject(Name, class'Class'));
		else {
			foreach AllObjects(class'Class', C) {
				if(string(C.Name) ~= Name && ClassIsChildOf(C, class'Ammunition')) {
					AC = class<Ammunition>(C);
					break;
				}
			}
		}

		if(AC != None) {
			SuperAmmoList.Length = SuperAmmoList.Length + 1;
			SuperAmmoList[SuperAmmoList.Length - 1] = AC;
		} else
			Warn("SuperAmmoClasses entry not found: "$Name);
	}
}

final function class<RPGAbility> ResolveAbility(string Alias)
{
	local class<RPGAbility> Loaded;
	local int i;
    
    if(Left(Alias, 1) == "@") {
        return class'RPGConfigAbility'.static.Resolve(Mid(Alias, 1));
    }
    
    //Normal abilities
	Alias = Repl(Alias, "#", "Ability_");
	for(i = 0; i < Abilities.Length; i++)
	{
		if(string(Abilities[i].Name) ~= Alias)
			return Abilities[i];
	}
	
	//Fallback, for seamless transitions from 1.5 or earlier
	Loaded = class<RPGAbility>(DynamicLoadObject(PackageName $ ".Ability" $ Alias, class'Class'));

	if(Loaded == None)
		Log("WARNING: Could not resolve ability alias:" @ Alias, 'TitanRPG');

	return Loaded;
}

static final function string GetAbilityAlias(class<RPGAbility> AbilityClass)
{
	local class<RPGGeneratedAbility> GenClass;

	GenClass = class<RPGGeneratedAbility>(AbilityClass);
	if(GenClass != None) {
		return "@" $ GenClass.default.Module.ModuleName;
	} else {
		return Repl(string(AbilityClass.Name), "Ability_", "#");
	}
}

static final function string GetGameSettingsName(GameInfo Game)
{
	return string(Game.class);
}

final function string ProcessPlayerName(RPGPlayerReplicationInfo RPRI)
{
	local string PlayerName;
	local int x, i;
	
	PlayerName = RPRI.PRI.PlayerName;
	for(x = 0; x < default.IgnoreNameTag.Length; x++)
	{
		//Strip every occurrence of the tag. The old loop could hang the
		//server forever: when the name was reduced to EXACTLY the tag
		//(e.g. a player named "[CLANTAG]", or "xy[CLANTAG]"), neither
		//Mid() call changed the string, so InStr() kept finding the tag
		//at index 0 and the loop never terminated. Each pass now either
		//shortens the name or bails out, so progress is guaranteed.
		i = InStr(PlayerName, default.IgnoreNameTag[x]);
		while(i >= 0)
		{
			if(i > 0)
				PlayerName = Mid(PlayerName, i);
				
			if(Len(PlayerName) <= Len(default.IgnoreNameTag[x]))
			{
				//name reduced to exactly the tag - nothing left to strip
				PlayerName = "";
				break;
			}
			
			PlayerName = Mid(PlayerName, Len(default.IgnoreNameTag[x]));
			i = InStr(PlayerName, default.IgnoreNameTag[x]);
		}
	}
	
	return PlayerName;
}

event PreBeginPlay() {
	local array<string> ConfigAbilityNames;
	local RPGConfigAbility Module;
	local class<RPGAbility> AbilityClass;
	local int i, x;
	
    x = InStr(string(default.class), ".");
    default.PackageName = Left(string(default.class), x);
    PackageName = default.PackageName;

	if(!Level.Game.IsA('Invasion'))
		bAutoAdjustInvasionLevel = false; //don't waste any time doing Invasion stuff if we're not in Invasion

	//OLTeamGames support
	bOLTeamGames = Level.Game.IsA('OLTeamGame');

	//Register stats as abilities internally, makes replication easier
	for(i = 0; i < Stats.Length; i++)
		Abilities[Abilities.Length] = Stats[i];

    //Generate ability modules
    class'RPGConfigAbility'.static.ResetAll();

    ConfigAbilityNames = class'RPGConfigAbility'.static.GetPerObjectNames("TitanRPG", string(class'RPGConfigAbility'.name));
    for(i = 0; i < ConfigAbilityNames.Length; i++) {
        Module = new(None, ConfigAbilityNames[i]) class'RPGConfigAbility';
        Module.ModuleName = ConfigAbilityNames[i];
        AbilityClass = Module.InitAbility();
        if(AbilityClass != None) {
            Abilities.Insert(0, 1);
            Abilities[0] = AbilityClass;
        } else {
            Warn("Failed to initialize ability for module" @ Module.ModuleName);
            break;
        }
    }

	//Check abilities
	x = 0;
	i = 0;
	while(i < Abilities.Length)
	{
		x++;
	
		if(Abilities[i] == None)
		{
			Log("WARNING: Entry #" @ x @ "in the Abilities list doesn't resolve to a valid ability class!", 'TitanRPG');
			Abilities.Remove(i, 1);
			continue;
		}
		else
		{
			i++;
		}
	}
	
	Super.PreBeginPlay();

	class'XGame.xPawn'.default.ControllerClass = class'RPGBot';
	
	if(Level.Game.PlayerControllerClassName ~= "XGame.xPlayer") //don't replace another mod's xPlayer replacement
		Level.Game.PlayerControllerClassName = PackageName $ ".TitanPlayerController";

	//swap in the pawn subclass that cycles weapons without recursion
	if(Level.Game.DefaultPlayerClassName ~= "InvasionProv1_7.InvasionProxPawn")
		Level.Game.DefaultPlayerClassName = PackageName $ ".RPGPlayerPawn";

	//Find specific settings for this gametype
	GameSettings = new(None, GetGameSettingsName(Level.Game)) class'RPGGameSettings';
	
	DeathMatch(Level.Game).bAllowTrans = GameSettings.bAllowTrans;
	DeathMatch(Level.Game).bAllowVehicles = GameSettings.bAllowVehicles;
}

event PostBeginPlay()
{
    local Mutator Mut;
	local GameObjective Objective;
	local HealableDamageGameRules HealRules;
	local RPGReplicationInfo RRI;
	local int x;
    
    //Disable ONS mutator as it disables adrenaline pickups
    for(Mut = Level.Game.BaseMutator; Mut != None; Mut = Mut.NextMutator) {
        if(Mut.IsA('ONSDefaultMut')) {
            Mut.Destroy();
            break;
        }
    }
	
	ResolveSuperAmmoClasses();

	//RPG Rules
	Rules = Spawn(class'RPGRules');
	Rules.RPGMut = self;
	Rules.PointsPerLevel = PointsPerLevel;
	Rules.LevelDiffExpGainDiv = LevelDiffExpGainDiv;
	
	Rules.NextGameRules = Level.Game.GameRulesModifiers;
	Level.Game.GameRulesModifiers = Rules;
	
	//Game objective observers
	foreach AllActors(class'GameObjective', Objective) {
        if(Objective.IsA('CTFBase')) { //CTF flag base
            Spawn(class'RPGFlagObserver', Objective);
        } else if(Objective.IsA('xBombSpawn')) { //BR ball spawn
            Spawn(class'RPGBallObserver', Objective);
        } else if(Objective.IsA('ONSPowerCore')) { //ONS power nodes and power cores
            Spawn(class'RPGPowerCoreObserver', Objective);
        }

        //TODO: ONS, Assault, Domination
	}
	
	//Healable damage rules
	HealRules = Spawn(class'HealableDamageGameRules');
	HealRules.NextGameRules = Rules.NextGameRules;
	Rules.NextGameRules = HealRules;

	//First wave XP rain, InvasionPro only
	if(InvasionPro(Level.Game) != None)
		Spawn(class'RPGExperienceRain');

	//Modifiers
	for(x = 0; x < WeaponModifiers.Length; x++)
		TotalModifierChance += WeaponModifiers[x].Chance;

	//Pickup spawner
    if(GameSettings.bEnablePickupSpawner) {
        Spawn(class'RPGPickupSpawner', Self);
    }
	
	//Save
	if(SaveDuringGameInterval > 0)
		NextSaveTime = Level.TimeSeconds + float(SaveDuringGameInterval);

	//Timer
	SetTimer(Level.TimeDilation, true);

	//Stuff
	if(StartingLevel < 1)
		StartingLevel = 1;

	//RPG replication info
	RRI = Spawn(class'RPGReplicationInfo');
	RRI.bShowMonsterLevel = bShowMonsterLevel;

	//Abilities
	RRI.NumAbilities = Abilities.Length;

	//Artifacts
	if(Artifacts.Length > RRI.MAX_ARTIFACTS)
		Log("WARNING:" @ Artifacts.Length @ "artifact classes were configured, but only" @ RRI.MAX_ARTIFACTS @ "are supported!", 'TitanRPG');
	
	for(x = 0; x < RRI.MAX_ARTIFACTS && x < Artifacts.Length; x++)
		RRI.Artifacts[x] = Artifacts[x];

	//Super
	Super.PostBeginPlay();
}

function string GetInventoryClassOverride(string InventoryClassName)
{
	InventoryClassName = Super.GetInventoryClassOverride(InventoryClassName);
	
	//OLTeamGames doesn't do this, but I want explicit support for it, so here we go
	if(bOLTeamGames)
	{
		if(InventoryClassName ~= "XWeapons.ShockRifle")
			return "OLTeamGames.OLTeamsShockRifle";
		else if(InventoryClassName ~= "Onslaught.ONSGrenadeLauncher")
			return "OLTeamGames.OLTeamsONSGrenadeLauncher";
		else if(InventoryClassName ~= "XWeapons.TransLauncher")
			return "OLTeamGames.OLTeamsTranslauncher";
	}

	if(InventoryClassName ~= "XWeapons.RocketLauncher")
		return PackageName $ ".RPGRocketLauncher";
	else if(InventoryClassName ~= "XWeapons.ShieldGun" || InventoryClassName ~= "OLTeamGames.OLTeamsShieldGun")
		return PackageName $ ".RPGShieldGun";
	else if(InventoryClassName ~= "XWeapons.LinkGun" || InventoryClassName ~= "OLTeamGames.OLTeamsLinkGun")
		return PackageName $ ".RPGLinkGun";
	else if(InventoryClassName ~= "Onslaught.ONSMineLayer" || InventoryClassName ~= "OLTeamGames.OLTeamsONSMineLayer")
		return PackageName $ ".RPGMineLayer";
	else if(InventoryClassName ~= "XWeapons.BallLauncher")
		return PackageName $ ".RPGBallLauncher";
	else if(InventoryClassName ~= "UTClassic.ClassicSniperRifle")
		return PackageName $ ".RPGClassicSniperRifle";

	return InventoryClassName;
}

function bool CheckReplacement(Actor Other, out byte bSuperRelevant)
{
	local int i;
	local WeaponLocker Locker;
    local RPGWeaponModifier WM;
    local RPGWeaponPickupModifier WPM;
    local RPGPlayerReplicationInfo RPRI;
	local Weapon W;
    local WeaponPickup WP;
	local string ClassName, NewClassName;

	if(Other == None)
		return true;
	
	//Disbale artifacts (game settings)
	if(Other.IsA('RPGArtifact') && !GameSettings.AllowArtifact(class<RPGArtifact>(Other.class)))
	{
    	bSuperRelevant = 0;
		return false;
    }
	
	if(Other.IsA('RPGArtifactPickup') && !GameSettings.AllowArtifact(class<RPGArtifact>(RPGArtifactPickup(Other).InventoryType)))
	{
    	bSuperRelevant = 0;
		return false;
    }
	
	if(Other.IsA('UnrealPawn'))
	{
		if(Other.IsA('Monster'))
		{
			Pawn(Other).HealthMax = Pawn(Other).Health; //fix, e.g. to allow healing properly
			
			//Each spawned Invasion monster rolls its own auto adjust factor
			if(Level.Game.IsA('Invasion') && bAutoAdjustInvasionLevel)
				GetMonsterScale(Monster(Other));

			//Floating name + level labels for Invasion monsters
			if(bShowMonsterLevel)
				AddMonsterLevelLabel(Monster(Other));
		}
	
		//Required Equipment
		for(i = 0; i < 16; i++)
			UnrealPawn(Other).RequiredEquipment[i] = GetInventoryClassOverride(UnrealPawn(Other).RequiredEquipment[i]);
		
		return true;
	}
	
	//Ball Launcher
	if(Other.IsA('xBombFlag'))
	{
		xBombFlag(Other).BombLauncherClassName = PackageName $ ".RPGBallLauncher";
		return true;
	}
	
    //Replace locker weapons
    if(Other.IsA('WeaponLocker')) {
        Locker = WeaponLocker(Other);
    
        for(i = 0; i < Locker.Weapons.length; i++) {
            if(Locker.Weapons[i].WeaponClass != None) {
                ClassName = String(Locker.Weapons[i].WeaponClass);
                NewClassName = GetInventoryClassOverride(ClassName);

                if(!(NewClassName ~= ClassName))
                    Locker.Weapons[i].WeaponClass = class<Weapon>(DynamicLoadObject(NewClassName, class'Class'));
            }
        }
    }
    
    //Replace weapon base weapons
    if(Other.IsA('xWeaponBase'))
    {
        ClassName = string(xWeaponBase(Other).WeaponType);
        NewClassName = GetInventoryClassOverride(ClassName);

        if(!(NewClassName ~= ClassName))
            xWeaponBase(Other).WeaponType = class<Weapon>(DynamicLoadObject(NewClassName, class'Class'));
        
        return true;
    }
    
    //Modified weapon pickup
    if(Other.IsA('WeaponPickup')) {
        WP = WeaponPickup(Other);
    
        //Thrown weapon
        if(WP.Instigator != None && WP.Instigator.Weapon != None) {
            //Add to thrown weapons
            RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(WP.Instigator.Controller);
            if(RPRI != None) {
                RPRI.AddThrownWeapon(WP.Instigator.Weapon.class);
            }
        
            //Apply modifier
            WM = class'RPGWeaponModifier'.static.GetFor(WP.Instigator.Weapon);
            if(WM != None) {
                WPM = class'RPGWeaponPickupModifier'.static.Modify(WP, WM);
            }
        }
    }
	
	//Weapon
	if(Other.IsA('Weapon'))
	{
		W = Weapon(Other);
	
		//WeaponFire
		for(i = 0; i < W.NUM_FIRE_MODES; i++)
		{
			if(W.FireModeClass[i] != None)
			{
				if (W.FireModeClass[i] == class'ONSAVRiLFire')
					W.FireModeClass[i] = class'RPGONSAVRiLFire';
				else if(W.FireModeClass[i] == class'TransFire' || string(W.FireModeClass[i]) ~= "OLTeamGames.OLTeamsTransFire")
					W.FireModeClass[i] = class'RPGTransFire';
                else if(W.FireModeClass[i] == class'FM_Sentinel_Fire')
                    W.FireModeClass[i] = class'RPGSentinelFire';
			}
		}
        
        //Assault rifle pickup fix
        if(W.PickupClass == class'AssaultRiflePickup') {
            W.PickupClass = class'RPGAssaultRiflePickup';
        }

		return true;
	}
    
    //Observe combos
    if(Other.IsA('Combo')) {
        Spawn(class'RPGComboObserver', Other);
    }
	
	//Force adrenaline on
	if(Other.IsA('Controller')) {
		Controller(Other).bAdrenalineEnabled = true;
        
        if(Level.Game.IsA('ONSOnslaughtGame') && MessagingSpectator(Other) == None) {
            //Mimic ONSDefaultMut, which has been removed
            Controller(Other).PlayerReplicationInfoClass = class'ONSPlayerReplicationInfo';
        }
	}
	
	return true;
}

//Replace an actor and then return the new actor
function Actor ReplaceWithActor(actor Other, string aClassName)
{
	local Actor A;
	local class<Actor> aClass;

	if ( aClassName == "" )
		return None;

	aClass = class<Actor>(DynamicLoadObject(aClassName, class'Class'));
	if ( aClass != None )
		A = Spawn(aClass,Other.Owner,Other.tag,Other.Location, Other.Rotation);
	if ( Other.IsA('Pickup') )
	{
		if ( Pickup(Other).MyMarker != None )
		{
			Pickup(Other).MyMarker.markedItem = Pickup(A);
			if ( Pickup(A) != None )
			{
				Pickup(A).MyMarker = Pickup(Other).MyMarker;
				A.SetLocation(A.Location
					+ (A.CollisionHeight - Other.CollisionHeight) * vect(0,0,1));
			}
			Pickup(Other).MyMarker = None;
		}
		else if ( A.IsA('Pickup') )
			Pickup(A).Respawntime = 0.0;
	}
	if ( A != None )
	{
		A.event = Other.event;
		A.tag = Other.tag;
		return A;
	}
	return None;
}

event Tick(float dt)
{
	//If stats are disabled, create the game stats override here
	if(!bGameStarted && !Level.Game.bWaitingToStartMatch)
	{
		//needed for anything?
		bGameStarted = true;
	}
}

function RPGPlayerReplicationInfo CheckRPRI(Controller C)
{
	local int x, i;
	local RPGPlayerReplicationInfo RPRI;

	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
	if(RPRI == None)
	{
		RPRI = class'RPGPlayerReplicationInfo'.static.CreateFor(C);
		ValidateData(RPRI);
		
		//Combos
		if(xPlayer(C) != None)
		{
			for(x = 0; x < Combos.Length; x++)
			{
				for(i = 0; i < 16 && xPlayer(C).ComboNameList[i] != ""; i++)
				{
					if(xPlayer(C).ComboNameList[i] ~= string(Combos[x]))
						i = 16; //break;
				}
				
				if(i < 16)
				{
					xPlayer(C).ComboNameList[i] = string(Combos[x]);
					xPlayer(C).ClientReceiveCombo(string(Combos[x]));
				}
			}
		}
        
        //Announcements
        RPRI.AnnounceBotRoles();
        RPRI.AnnounceMyRole();
	}
	return RPRI;
}

function ModifyPlayer(Pawn Other)
{
	local RPGPlayerReplicationInfo RPRI;
	local int x;
	local Inventory Inv;
	local class<RPGWeaponModifier> ModifierClass;
	
	Super.ModifyPlayer(Other);

	if(Other.Controller == None || !Other.Controller.bIsPlayer)
		return;
        
	RPRI = CheckRPRI(Other.Controller);
	if(RPRI == None)
	{
		Warn("No RPRI for " $ Other.GetHumanReadableName() $ "!");
		return;
	}

	if(GameSettings.bAllowTrans)
	{
		class'Util'.static.GiveInventory(Other,
			class<Inventory>(DynamicLoadObject(
				Level.Game.BaseMutator.GetInventoryClassOverride("XWeapons.TransLauncher"), class'Class')));
	}
	
	if(GameSettings.bAllowArtifacts)
	{
		for(x = 0; x < DefaultArtifacts.Length; x++)
			class'Util'.static.GiveInventory(Other, DefaultArtifacts[x]);
	}

    //Modify starting weapons
    if(GameSettings.WeaponModifierChance > 0 && GameSettings.bMagicalStartingWeapons) {
        for(Inv = Other.Inventory; Inv != None; Inv = Inv.Inventory) {
            if(Inv.IsA('Weapon')) {
                ModifierClass = GetRandomWeaponModifier(Weapon(Inv).class, Other);
                if(ModifierClass != None) {
                    ModifierClass.static.Modify(Weapon(Inv), -100, GameSettings.bNoUnidentified);
                }
            }
        }
        
        Other.Controller.ClientSwitchToBestWeapon();
    }

	//set pawn's properties
	RPRI.ModifyPlayer(Other);
}

function EndGame()
{
	local Controller C;
	local RPGPlayerReplicationInfo RPRI;
	
	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(C.bIsPlayer && C.PlayerReplicationInfo != None)
		{
			RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
			if(RPRI != None)
				RPRI.GameEnded();
		}
	}
	
	/*
		Saving the player data causes a hangup if the server database is large,
		therefore put it back one second to avoid the "end game lag" effect  -pd
	*/
	SetTimer(1.0, false);
}

function DriverEnteredVehicle(Vehicle V, Pawn P)
{
	local TransLauncher TL;
	local Inventory Inv;
	local int i;
	local array<RPGArtifact> MyArtifacts;
	local RPGPlayerReplicationInfo RPRI;
	
	//if this player has a translocator and the beacon isn't broken, return it to the player!
	TL = TransLauncher(P.FindInventoryType(class'TransLauncher'));
	if(TL != None && TL.TransBeacon != None && !TL.TransBeacon.Disrupted())
	{
		TL.TransBeacon.Destroy();
		TL.TransBeacon = None;
	}
	
	//disable spawn protection for the vehicle!!
	if(Level.TimeSeconds - V.SpawnTime < DeathMatch(Level.Game).SpawnProtectionTime)
		V.SpawnTime = Level.TimeSeconds - DeathMatch(Level.Game).SpawnProtectionTime - 1;

	//modify vehicle
	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(V.Controller);
	if (RPRI != None)
		RPRI.DriverEnteredVehicle(V, P);

	//move all artifacts from driver to vehicle, so player can still use them
	for(Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		if(RPGArtifact(Inv) != None)
			MyArtifacts[MyArtifacts.length] = RPGArtifact(Inv);
	}
	
	//hack - temporarily give the pawn its Controller back because RPGArtifact.Activate() needs it
	P.Controller = V.Controller;
	for (i = 0; i < MyArtifacts.length; i++)
	{
		if(MyArtifacts[i].bActive)
		{
			//turn it off first
			MyArtifacts[i].ActivatedTime = 0.f; //force it to allow deactivation
			MyArtifacts[i].Activate();
		}
		
		if(MyArtifacts[i] == P.SelectedItem)
			V.SelectedItem = MyArtifacts[i];
			
		P.DeleteInventory(MyArtifacts[i]);
		MyArtifacts[i].GiveTo(V);
	}
	P.Controller = None;

	Super.DriverEnteredVehicle(V, P);
}

function DriverLeftVehicle(Vehicle V, Pawn P)
{
	local Inventory Inv;
	local array<RPGArtifact> MyArtifacts;
	local int i;
	local RPGPlayerReplicationInfo RPRI;
	
	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(P.Controller);
	if(RPRI != None)
		RPRI.DriverLeftVehicle(V, P);

	//move all artifacts from vehicle to driver
	for(Inv = V.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		if(RPGArtifact(Inv) != None)
			MyArtifacts[MyArtifacts.length] = RPGArtifact(Inv);
	}

	for(i = 0; i < MyArtifacts.length; i++)
	{
		if(MyArtifacts[i].bActive)
		{
			//hack - temporarily give the vehicle its Controller back because RPGArtifact::Activate() needs it
			V.Controller = P.Controller;
			MyArtifacts[i].ActivatedTime = 0.f; //force it to allow deactivation
			MyArtifacts[i].Activate();
			V.Controller = None;
		}
		
		if(MyArtifacts[i] == V.SelectedItem)
			P.SelectedItem = MyArtifacts[i];

		V.DeleteInventory(MyArtifacts[i]);
		MyArtifacts[i].GiveTo(P);
	}

	Super.DriverLeftVehicle(V, P);
}

function bool CanEnterVehicle(Vehicle V, Pawn P)
{
	local RPGPlayerReplicationInfo RPRI;
	local int i;
	
	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(P.Controller);
	if(RPRI != None)
	{
		for(i = 0; i < RPRI.Abilities.length; i++)
		{
			if(RPRI.Abilities[i].bAllowed)
			{
				if(!RPRI.Abilities[i].CanEnterVehicle(V))
					return false;
			}
		}
	}
	
	return Super.CanEnterVehicle(V, P);
}

function bool CanLeaveVehicle(Vehicle V, Pawn P)
{
	return Super.CanLeaveVehicle(V, P);
}

function int GetRequiredXpForLevel(int Level) {
    //Reminder: Levels[i] is the experience required to reach level i, not i-1 !
    if(Level < Levels.Length) {
        return Levels[Level];
    } else if(bLevelCap) {
        return 0;
    } else {
        return Levels[Levels.Length - 1] + MaxLevelReqExpPerLevel * (Level - Levels.Length + 1);
    }
}

//Check the player data at the given index for errors (too many/not enough stat points, invalid abilities)
//Converts the data by giving or taking the appropriate number of stat points and refunding points for abilities bought that are no longer allowed
//This allows the server owner to change points per level settings and/or the abilities allowed and have it affect already created players properly
//This method also makes sure the "experience needed" is synchronized with the configuration.
//If the "experience needed" has changed in the config, the player's experience will be adjusted so it fits.
function ValidateData(RPGPlayerReplicationInfo RPRI) {
	local int ShouldBe, TotalPoints, x, y;
    local float Pct, XP;
    local bool bSave;

    //Validate stats and abilities
	for(x = 0; x < RPRI.Abilities.length; x++)
	{
		if(class'Util'.static.InArray(RPRI.Abilities[x].class, Abilities) >= 0)
		{
            if(RPRI.Abilities[x].AbilityLevel > RPRI.Abilities[x].MaxLevel) {
                Log(RPRI.RPGName @ "has level" @ RPRI.Abilities[x].AbilityLevel @ "of" @ RPRI.Abilities[x].AbilityName $
                    ", but max is" @ RPRI.Abilities[x].MaxLevel @ "- fixed.", 'TitanRPG');
                
                RPRI.Abilities[x].AbilityLevel = RPRI.Abilities[x].MaxLevel;
                bSave = true;
            }
        
			for(y = 0; y < RPRI.Abilities[x].AbilityLevel; y++)
				TotalPoints += RPRI.Abilities[x].CostForNextLevel(y);
		}
		else
		{
			for(y = 0; y < RPRI.Abilities[x].AbilityLevel; y++)
				RPRI.PointsAvailable += RPRI.Abilities[x].CostForNextLevel(y);
				
			Log("Ability" @ RPRI.Abilities[x] @ "was in" @ RPRI.RPGName $ "'s data but is not an available ability - removed (stat points refunded)", 'TitanRPG');
			RPRI.Abilities.Remove(x, 1);
			x--;
		}
	}
	
	TotalPoints += RPRI.PointsAvailable;
	
	ShouldBe = StartingStatPoints + ((RPRI.RPGLevel - 1) * PointsPerLevel);
	if(TotalPoints != ShouldBe)
	{
		Warn(RPRI.RPGName @ "had" @ TotalPoints @ "total stat points at Level" @ RPRI.RPGLevel $
            ", should be" @ ShouldBe $ ", PointsAvailable changed by" @ string(ShouldBe - TotalPoints) @
            "to compensate.");
		/*Log("Here's a breakdown:", 'TitanRPG');
		Log(RPRI.PointsAvailable $ " (Points available)", 'TitanRPG');
		for (x = 0; x < RPRI.Abilities.Length; x++)
		{
			for(y = 0; y < RPRI.Abilities[x].AbilityLevel; y++)
				Log("+ " $ RPRI.Abilities[x].CostForNextLevel(y) $ " (" $ RPRI.Abilities[x].default.AbilityName $ " " $ (y + 1) $ ")", 'TitanRPG');
		}
		Log("= " $ TotalPoints, 'TitanRPG');
		Log("", 'TitanRPG');*/
		
		RPRI.PointsAvailable += ShouldBe - TotalPoints;
        
        if(RPRI.AIBuild != None) {
            //Update AI build
            RPRI.AIBuild.Build(RPRI);
        }
        
        bSave = true;
	}
    
    //Validate XP scale
    ShouldBe = GetRequiredXpForLevel(RPRI.RPGLevel);
    if(RPRI.NeededExp != ShouldBe) {
        if(RPRI.NeededExp > 0 && ShouldBe > 0) {
            Pct = RPRI.Experience / float(RPRI.NeededExp);
            XP = Pct * float(ShouldBe);
        } else {
            XP = RPRI.Experience;
        }
        
        Warn(RPRI.RPGName @ "needs" @ RPRI.NeededExp @ "XP to get to level" @ string(RPRI.RPGLevel + 1) $
            ", should be" @ ShouldBe $ ", XP adjusted from" @ RPRI.Experience @ "to" @ XP @
            "to compensate.");
        
        RPRI.NeededExp = ShouldBe;
        RPRI.Experience = XP;
        
        if(RPRI.PlayerLevel != None) {
            RPRI.PlayerLevel.Experience = XP;
            RPRI.PlayerLevel.ExpNeeded = ShouldBe;
        }
        
        bSave = true;
    }
    
    if(bSave) {
        //Stats were applied from the saved levels before this check, so recalculate them from the corrected levels
        RPRI.ModifyStats();
        RPRI.SaveData();
    }
}

function bool CheckPDP(Pawn Other, class<Weapon> WeaponType) {
    local RPGPlayerReplicationInfo RPRI;

    //PDP protection
    RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Other.Controller);
    if(RPRI != None && RPRI.HasThrownWeapon(WeaponType)) {
        return false;
    } else {
        return true;
    }
}

function class<RPGWeaponModifier> GetRandomWeaponModifier(class<Weapon> WeaponType, Pawn Other, optional bool bForceModifier)
{
	local int x, Chance;

    //Generate
    //TODO: fair algorithm (this one favors those first in the list)
    if(WeaponModifiers.Length > 0) {
        if(bForceModifier || FRand() < GameSettings.WeaponModifierChance)
        {
            Chance = Rand(TotalModifierChance);
            for (x = 0; x < WeaponModifiers.Length; x++)
            {
                Chance -= WeaponModifiers[x].Chance;
                if (Chance < 0 && WeaponModifiers[x].ModifierClass.static.AllowedFor(WeaponType, Other))
                    return WeaponModifiers[x].ModifierClass;
            }
        }
    }
	return None;
}

function NotifyLogout(Controller Exiting)
{
	local RPGPlayerReplicationInfo RPRI;
	
	Super.NotifyLogout(Exiting);
	
	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Exiting);
	if(RPRI != None)
	{
		RPRI.SaveData();
		RPRI.Destroy();
	}
}

//Server: spectators have no pawn, so they get no RPRI. Give each one an RPGSpectatorInfo owned by its
//PlayerController so its client can request the tier tables. Destroys the ones whose controller is gone.
function SpawnSpectatorInfos()
{
	local Controller C;
	local PlayerController PC;
	local RPGSpectatorInfo SI;
	local bool bHasInfo;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		PC = PlayerController(C);
		if(PC == None || PC.Pawn != None || PC.Player == None)
			continue;

		bHasInfo = false;
		foreach DynamicActors(class'RPGSpectatorInfo', SI)
		{
			if(SI.Owner == PC)
				bHasInfo = true;
		}
		if(!bHasInfo)
		{
			SI = Spawn(class'RPGSpectatorInfo', PC);
			if(SI != None)
			{
				SI.bDebugLog = bDebugLog;
				if(bDebugLog)
					Log("RPGSpectatorInfo: spawned for spectator " $ PC.PlayerReplicationInfo.PlayerName, 'TitanRPG');
			}
		}
	}

	foreach DynamicActors(class'RPGSpectatorInfo', SI)
	{
		if(SI.Owner == None)
		{
			if(bDebugLog)
				Log("RPGSpectatorInfo: destroyed orphan info", 'TitanRPG');
			SI.Destroy();
		}
	}
}

function Timer()
{
	local int PlayerLevel;

	UpdateTempBots();
	SpawnSpectatorInfos();

	if(SaveDuringGameInterval > 0 && Level.TimeSeconds >= NextSaveTime)
	{
		NextSaveTime = Level.TimeSeconds + float(SaveDuringGameInterval);
		SaveData();
	}

	//find the player level used for auto adjustment: the lowest level, or
	//the average of all player levels when bAverageAllPlayerLevels is on
	if(Level.Game.IsA('Invasion') && bAutoAdjustInvasionLevel)
	{
		PlayerLevel = GetEffectivePlayerLevel();
	}
		
	InvasionPlayerLevel = PlayerLevel;
}

//Damage adjustment for one Invasion monster, using the factor it rolled at spawn.
//Returns 0 when there is no player level to adjust from.
final function float GetMonsterDamageAdjustment(Monster M)
{
	local float Adjustment;

	if(M == None || InvasionPlayerLevel <= 0 || Invasion(Level.Game) == None)
		return 0;

	Adjustment =
		0.0025f * float(PointsPerLevel) * (
		2 * (Invasion(Level.Game).WaveNum + 1) +
		float(InvasionPlayerLevel) * GetMonsterScale(M));

	//FIX: clamp the adjustment. Without a cap, high player levels
	//(this server has no level cap) or late waves push the factor
	//past 1.0, at which point the NetDamage subtraction reduces
	//monster damage to zero or below - making them undamageable
	//(and beyond 1.0 they would actually HEAL from hits).
	if(MaxInvasionDamageAdjustment > 0 && Adjustment > MaxInvasionDamageAdjustment)
		Adjustment = MaxInvasionDamageAdjustment;

	return Adjustment;
}

//The auto adjust factor a monster rolled when it spawned, between
//InvasionAutoAdjustFactorMin and InvasionAutoAdjustFactorMax. Monsters
//that somehow lack a roll get one on first use.
final function float GetMonsterScale(Monster M)
{
	local RPGMonsterScaleInv Inv;
	local float Lo, Hi;

	Inv = RPGMonsterScaleInv(M.FindInventoryType(class'RPGMonsterScaleInv'));
	if(Inv == None)
	{
		Lo = InvasionAutoAdjustFactorMin;
		Hi = InvasionAutoAdjustFactorMax;
		if(Hi < Lo)
			Hi = Lo;

		Inv = Spawn(class'RPGMonsterScaleInv', M);
		if(Inv == None)
			return Lo;

		Inv.Factor = Lo + FRand() * (Hi - Lo);
		Inv.GiveTo(M);
	}

	return Inv.Factor;
}



//Temporary bots: the first bot is persistent, then every other bot is temporary,
//so there are floor(total bots / 2) temporary bots. Called when a bot joins.
final function bool ShouldBeTempBot(Controller NewBot)
{
	local Controller C;
	local int Bots, TempBots;
	local RPGPlayerReplicationInfo RPRI;

	if(!bFakeBotLevels)
		return False;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(C == NewBot || !C.IsA('Bot'))
			continue;

		Bots++;
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
		if(RPRI != None && RPRI.bTempBot)
			TempBots++;
	}

	//Bots + 1 is the total including the new bot
	return TempBots < (Bots + 1) / 2;
}

//Level for a temporary bot. Only humans with a living pawn count: the average level of the living humans
//on its team, or of all living humans if its team has none. With no living humans (all spectating or dead),
//it is the average level of the real (non-temporary) bots, so it keeps pace with the game until humans spawn again.
final function int GetTempBotLevel(RPGPlayerReplicationInfo BotRPRI)
{
	local Controller C;
	local RPGPlayerReplicationInfo RPRI;
	local int TeamSum, TeamCount, AllSum, AllCount, RealBotSum, RealBotCount;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
		if(RPRI == None)
			continue;

		if(PlayerController(C) == None)
		{
			if(C.IsA('Bot') && !RPRI.bTempBot)
			{
				RealBotCount++;
				RealBotSum += RPRI.RPGLevel;
			}
			continue;
		}

		if(C.Pawn == None || C.Pawn.Health <= 0)
			continue;

		AllSum += RPRI.RPGLevel;
		AllCount++;

		if(C.PlayerReplicationInfo != None && C.PlayerReplicationInfo.Team == BotRPRI.PRI.Team)
		{
			TeamSum += RPRI.RPGLevel;
			TeamCount++;
		}
	}

	if(TeamCount > 0)
		return int(float(TeamSum) / float(TeamCount) + 0.5);
	if(AllCount > 0)
		return int(float(AllSum) / float(AllCount) + 0.5);
	if(RealBotCount > 0)
		return int(float(RealBotSum) / float(RealBotCount) + 0.5);
	return StartingLevel;
}

//Keeps every temporary bot at the current team average level
final function UpdateTempBots()
{
	local Controller C;
	local RPGPlayerReplicationInfo RPRI;
	local int NewLevel;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(!C.IsA('Bot'))
			continue;

		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
		if(RPRI == None || !RPRI.bTempBot)
			continue;

		NewLevel = GetTempBotLevel(RPRI);
		if(NewLevel != RPRI.RPGLevel)
			RPRI.SetTempLevel(NewLevel);
	}
}

//Returns the player level used for Invasion auto-adjustment: the lowest
//living player level, or the average of living player levels when
//bAverageAllPlayerLevels is enabled (rounded to the nearest level).
//Dead players are ignored; if nobody is alive, all players are used.
//Returns 0 if no players have RPG data yet.
final function int GetEffectivePlayerLevel()
{
	local int Living;

	Living = CalcPlayerLevel(true);
	if(Living > 0)
		return Living;

	return CalcPlayerLevel(false);
}

final function int CalcPlayerLevel(bool bLivingOnly)
{
	local int LevelCount, LevelSum, Effective;
	local RPGPlayerReplicationInfo RPRI;
	local Controller C;

	Effective = 0;
	LevelCount = 0;
	LevelSum = 0;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
		if(RPRI != None && !RPRI.bTempBot && (!bLivingOnly || (C.Pawn != None && C.Pawn.Health > 0)))
		{
			LevelCount++;
			LevelSum += RPRI.RPGLevel;
			if(Effective == 0 || RPRI.RPGLevel < Effective)
				Effective = RPRI.RPGLevel;
		}
	}

	if(bAverageAllPlayerLevels && LevelCount > 0)
	{
		//average of all player levels, rounded to the nearest level
		Effective = int(float(LevelSum) / float(LevelCount) + 0.5);
	}

	return Effective;
}

//Returns the RPG level shown above an Invasion monster. Mirrors the level
//component of the monster damage adjustment formula so the displayed number
//matches how the auto-adjustment scales the monsters.
final function int GetMonsterLevel(Monster M)
{
	local int WaveLevel;

	if(!Level.Game.IsA('Invasion'))
		return 0;

	WaveLevel = 2 * (Invasion(Level.Game).WaveNum + 1);

	if(bAutoAdjustInvasionLevel)
		return int(float(WaveLevel) + float(GetEffectivePlayerLevel()) * GetMonsterScale(M) + 0.5);

	return WaveLevel;
}

//Attaches a replicated name + level label to an Invasion monster when
//bShowMonsterLevel is enabled. Pets (spawned by players, owned by a
//Controller) are skipped - the label is meant for wild monsters.
final function AddMonsterLevelLabel(Monster M)
{
	local RPGMonsterLevelInv Inv;
	local string MonsterName;

	if(M == None || (M.Owner != None && M.Owner.IsA('Controller')))
		return;

	MonsterName = class'MonsterNameTable'.static.GetOverride(M.Class);
	if(MonsterName == "")
		MonsterName = M.GetHumanReadableName();
	if(MonsterName == "")
		MonsterName = Mid(string(M.Class), InStr(string(M.Class), ".") + 1);

	Inv = Spawn(class'RPGMonsterLevelInv', M);
	if(Inv != None)
	{
		Inv.RPGMut = Self;
		Inv.MonsterName = MonsterName;
		Inv.MonsterLevel = GetMonsterLevel(M);
		Inv.GiveTo(M);
	}
}

function SaveData()
{
	local Controller C;
	local RPGPlayerReplicationInfo RPRI;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
		if(RPRI != None)
			RPRI.SaveData();
	}
	
	Log("TitanRPG player data has been saved!", 'TitanRPG');
}

function SwitchBuild(RPGPlayerReplicationInfo RPRI, string NewBuild)
{
	local Inventory Inv, NextInv;
	local Controller C;
	local PlayerReplicationInfo PRI;

	C = RPRI.Controller;
	PRI = RPRI.PRI;

	if(NewBuild == "" || RPRI.RPGName ~= NewBuild)
		return;

	RPRI.SaveData();

	if(PRI.PlayerName != NewBuild && PlayerController(C) != None)
		RPRI.ClientSetName(NewBuild);

	if(C.Pawn != None)
	{
		//Wipe the whole chain - capture the next item BEFORE destroying the
		//current one. The old loop advanced first and then destroyed, which
		//skipped the first item and called Destroy() on None at the end of
		//the chain (Accessed None).
		Inv = C.Pawn.Inventory;
		while(Inv != None)
		{
			NextInv = Inv.Inventory;
			Inv.Destroy();
			Inv = NextInv;
		}
		
		C.Pawn.Suicide(); //DIE!!!
	}

	C.Adrenaline = 0;

	//Reset score
	RPRI.PRI.Score = 0.f;
	
	//"reconnect"
	RPRI.Destroy();
}

function string NewRecommendCombo(string ComboName, AIController C) {
    local RPGPlayerReplicationInfo RPRI;
    
    RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
    if(RPRI != None && RPRI.HasAbility(class'Ability_ComboTeamBooster') > 0) {
        //this bot is a medic, tell him to do the team booster combo!
        return string(class'ComboTeamBooster');
    } else if(RPRI != None && RPRI.HasAbility(class'Ability_ComboSuperSpeed') > 0 && InStr(ComboName, "Speed") >= 0) {
        //this bot was told to do the speed combo, but has super speed - use that instead!
        return string(class'ComboSuperSpeed');
    } else {
        return Super.NewRecommendCombo(ComboName, C);
    }
}

function ServerTraveling(string URL, bool bItems)
{
	//Save data again, as people might have bought something after the game ended
	SaveData();
	
	Super.ServerTraveling(URL, bItems);
}

function Mutate(string MutateString, PlayerController Sender)
{
	local array<string> Args;
	local bool bIsAdmin, bIsSuperAdmin;
	local int i, x;
	local class<RPGArtifact> ArtifactClass;
	local RPGWeaponModifier WM;
	local class<RPGWeaponModifier> WMClass;
	local class<Actor> ActorClass;
	local vector Loc;
	local rotator Rotate;
	local RPGPlayerReplicationInfo RPRI;
	local NavigationPoint N;
	local Vehicle V;
	local ONSVehicle OV;
	local class<ONSWeaponPawn> OWP;
	local Weapon W;
	local WeaponFire WF;
	local Controller C;
	local Emitter E;
	local Actor Spawned;
	local Inventory Inv;
	local bool bAll;
	local string Game;
	local Pawn Cheat;
	local Controller CheatController;
	local Monster M;
	local class<RPGEffect> EffectClass;
	local RPGEffect Effect;
    local RPGArtifact A;
	
	bIsAdmin = Sender.PlayerReplicationInfo.bAdmin;
	bIsSuperAdmin = false;
	
	for(i = 0; i < AdminGUID.length; i++)
	{
		if(AdminGUID[i] ~= Sender.GetPlayerIdHash())
		{
			bIsAdmin = true;
			bIsSuperAdmin = true;
			break;
		}
	}
	
	Split(MutateString, " ", Args);
	
	if(Args.Length > 0)
	{
		if(Sender.Pawn != None)
		{
			Cheat = Sender.Pawn;
			CheatController = Sender;
		}
		else if(Sender.ViewTarget != None && Sender.ViewTarget.IsA('xPawn'))
		{
			Cheat = Pawn(Sender.ViewTarget);
			CheatController = Cheat.Controller;
		}
		
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(CheatController);
	
		//admin tools
		if(bIsAdmin || bIsSuperAdmin)
		{
			if(Args[0] ~= "damagelog")
			{
				Rules.bDamageLog = !Rules.bDamageLog;
				
				if(Rules.bDamageLog)
					Sender.ClientMessage("Damage log is ON!");
				else
					Sender.ClientMessage("Damage log is OFF!");
			}
			else if(Args[0] ~= "save")
			{
				Log(Sender.PlayerReplicationInfo.PlayerName $ " has forced a save!", 'TitanRPG');
				SaveData();
				return;
			}
			else if(Args[0] ~= "summonrange")
			{
				if(Args.Length < 4 || !(Args[1] ~= "cost" || Args[1] ~= "cooldown"))
				{
					Sender.ClientMessage("Usage: mutate summonrange cost|cooldown <min> <max>");
					return;
				}
				
				x = int(Args[2]);
				i = int(Args[3]);
				if(x < 0 || i < x)
				{
					Sender.ClientMessage("Min must be 0 or more, and max must be at least min.");
					return;
				}
				
				if(Args[1] ~= "cost")
				{
					class'Ability_MonsterSummon'.default.DiscoverCostMin = x;
					class'Ability_MonsterSummon'.default.DiscoverCostMax = i;
				}
				else
				{
					class'Ability_MonsterSummon'.default.DiscoverCooldownMin = x;
					class'Ability_MonsterSummon'.default.DiscoverCooldownMax = i;
				}
				class'Ability_MonsterSummon'.static.StaticSaveConfig();
				
				Log(Sender.PlayerReplicationInfo.PlayerName $ " set summon " $ Args[1] $ " range to " $ x $ "-" $ i, 'TitanRPG');
				Sender.ClientMessage("Summon " $ Args[1] $ " range set to " $ x $ "-" $ i $ ". Players get it on their next respawn.");
				return;
			}
			else if(Args[0] ~= "fatality")
			{
				if(Args.Length > 1)
				{
					bAll = (Args[1] ~= "all");
					
					for(C = Level.ControllerList; C != None; C = C.NextController)
					{
						if(C.Pawn != None && (bAll || Args[1] ~= C.GetHumanReadableName()))
						{
							E = Spawn(class'RedeemerExplosion',,, C.Pawn.Location, Rot(0, 16384, 0));
							
							if(Level.NetMode == NM_DedicatedServer)
								E.LifeSpan = 0.7;
							
							C.Pawn.PlaySound(Sound'WeaponSounds.redeemer_explosionsound');
							C.Pawn.MakeNoise(1.0);
							C.Pawn.Died(None, class'DamTypeFatality', Location);
							
							if(PlayerController(C) != None)
								PlayerController(C).ClientMessage("FATALITY!");
						}
					}
				}
				else if(Cheat != None)
				{
					E = Spawn(class'RedeemerExplosion',,, C.Pawn.Location, Rot(0, 16384, 0));
					
					if(Level.NetMode == NM_DedicatedServer)
						E.LifeSpan = 0.7;
		
					Cheat.PlaySound(Sound'WeaponSounds.redeemer_explosionsound');
					Cheat.MakeNoise(1.0);
					Cheat.Died(None, class'DamTypeFatality', Location);
					
					if(PlayerController(CheatController) != None)
						PlayerController(CheatController).ClientMessage("FATALITY!");
				}
			}
		}
		
		//only superadmin
		if(bIsSuperAdmin)
		{
			if(Args[0] ~= "travel" && Args.Length > 1)
			{
				if(Args.Length > 2)
					Game = Args[2];
				else
					Game = string(Level.Game.class);
				
				Level.ServerTravel(Args[1] $ "?Game=" $ Game $ "?Mutator=TitanRPG_DorianV1.MutTitanRPG", false);
				return;
			}
		}

		//cheats
		if(bAllowCheats || bIsSuperAdmin || Level.NetMode == NM_Standalone)
		{
			if(Args[0] ~= "summon" && Args.Length > 1)
			{
				ActorClass = class<Actor>(DynamicLoadObject(Args[1], class'Class'));
				if(ActorClass != None)
				{
					if(Cheat != None)
					{
						Rotate = Cheat.Rotation;
					
						Loc = 
							Cheat.Location + 
							vector(Rotate) * 
							1.5f * (ActorClass.default.CollisionRadius + Cheat.CollisionRadius);
						
						Loc.Z = Cheat.Location.Z + ActorClass.default.CollisionHeight;
					}
					else
					{
						//spectating freely
						Rotate = Sender.Rotation;
						Loc = Sender.Location;
					}

					Spawned = Spawn(ActorClass, None, '', Loc, Rotate);
					
					if(Vehicle(Spawned) != None)
						Vehicle(Spawned).bTeamLocked = false;
					
					if(Spawned != None)
						Sender.ClientMessage("Spawned a " $ ActorClass);
					else
						Sender.ClientMessage("Failed to spawn a " $ ActorClass);
				}
				else
				{
					Sender.ClientMessage("Class " $ Args[1] $ " not found!");
				}
				return;
			}
			else if(Cheat != None && Args[0] ~= "invis")
			{
				if(Cheat.DrawType == DT_None)
				{
					Cheat.SetDrawType(DT_Mesh);
					Sender.ClientMessage("No longer invisible.");
				}
				else
				{
					Cheat.SetDrawType(DT_None);
					Sender.ClientMessage("You are now INVISIBLE");
				}
				return;
			}
			else if(Args[0] ~= "xp" && Args.Length > 0 && RPRI != None)
			{
				RPRI.Experience = float(Args[1]);
			}
			else if(Args[0] ~= "level" && Args.Length > 0 && RPRI != None)
			{
				RPRI.SetLevel(int(Args[1]));
			}
			else if(Args[0] ~= "god")
			{
				CheatController.bGodMode = !CheatController.bGodMode;
			
				if(CheatController.bGodMode)
					Sender.ClientMessage("God mode is ON!");
				else
					Sender.ClientMessage("God mode is OFF!");
				
				return;
			}
			else if(Cheat != None && Args[0] ~= "ruler")
			{
				foreach AllActors(class'NavigationPoint', N)
				{
					if(N.IsA('ONSPowerCore'))
						N.Bump(Cheat);
				}
				return;
			}
			else if(Args[0] ~= "nextwave" && Level.Game.IsA('Invasion'))
			{
				//Kill all monsters
				foreach DynamicActors(class'Monster', M)
				{
					if(FriendlyMonsterController(M.Controller) == None)
						M.Suicide();
				}
				
				//End wave
				Invasion(Level.Game).NumMonsters = 0;
				Invasion(Level.Game).WaveEndTime = Level.TimeSeconds;
				Invasion(Level.Game).bWaveInProgress = false;
				Invasion(Level.Game).WaveCountDown = 15;
				Invasion(Level.Game).WaveNum++;
			}
			else if(Cheat != None && (Args[0] ~= "make" || Args[0] ~= "wm") && Args.Length > 1)
			{
                if(Args[1] ~= "None") {
                    class'RPGWeaponModifier'.static.RemoveModifier(Cheat.Weapon);
                } else {
                    WMClass = class<RPGWeaponModifier>(DynamicLoadObject(PackageName $ ".WeaponModifier_" $ Args[1], class'Class'));
                    if(WMClass != None) {
                        x = WMClass.static.GetRandomModifierLevel();
                    
                        if(Args.Length > 2 && Args[2] != "")
                            x = int(Args[2]);
                    
                        WM = WMClass.static.Modify(
                            Cheat.Weapon, x, true, true);
                    }
                    else {
                        Sender.ClientMessage("WeaponModifier class '" $ Args[1] $ "' not found!");
                    }
                }
				return;
			}
            else if(Cheat != None && Args[0] ~= "cd")
            {
                for(Inv = Cheat.Inventory; Inv != None; Inv = Inv.Inventory) {
                    A = RPGArtifact(Inv);
                    if(A != None) {
                        A.NextUseTime = Level.TimeSeconds - 1;
                        A.ClientNotifyCooldown(-1);
                    }
                }
            }
			else if(Cheat != None && Args[0] ~= "effect" && Args.Length > 1)
			{
				EffectClass = class<RPGEffect>(DynamicLoadObject(PackageName $ ".Effect_" $ Args[1], class'Class'));
				if(EffectClass != None)
				{
					Effect = EffectClass.static.Create(Cheat, Sender);
					if(Effect != None)
						Effect.Start();
					else
						Sender.ClientMessage("Effect '" $ Args[1] $ "' not applicable.");
				}
				else
				{
					Sender.ClientMessage("Effect class '" $ Args[1] $ "' not found!");
				}
				return;
			}
			else if(Cheat != None && Args[0] ~= "ammo")
			{
				for(Inv = Cheat.Inventory; Inv != None; Inv = Inv.Inventory)
				{
					if(Inv.IsA('Weapon'))
						Weapon(Inv).SuperMaxOutAmmo();
				}
				return;
			}
			else if(Cheat != None && Args[0] ~= "artifacts")
			{
				for(x = 0; x < Artifacts.Length; x++)
					class'Util'.static.GiveInventory(Cheat, Artifacts[x]);

				return;
			}
			else if(Cheat != None && Args[0] ~= "artifact" && Args.Length > 1)
			{
				ArtifactClass = class<RPGArtifact>(DynamicLoadObject(PackageName $ ".Artifact_" $ Args[1], class'Class'));
				if(ArtifactClass != None)
					class'Util'.static.GiveInventory(Cheat, ArtifactClass);
				else
					Sender.ClientMessage("Artifact class '" $ Args[1] $ "' not found!");
			
				return;
			}
			else if(Cheat != None && Args[0] ~= "adren" && Args.Length > 1)
			{
				CheatController.Adrenaline = Max(0, int(Args[1]));
				return;
			}
			else if(Cheat != None && Args[0] ~= "health" && Args.Length > 1)
			{
				Cheat.Health = Max(1, int(Args[1]));
				return;
			}
		}
		
		//anyone
		if(Args[0] ~= "weaponinfo")
		{
			if(Sender.Pawn != None && Sender.Pawn.Weapon != None)
			{
				W = Sender.Pawn.Weapon;
				
				Log("WeaponInfo:", 'TitanRPG');
				Log("Class = " $ W.class, 'TitanRPG');
				
				Log("InventoryGroup = " $ W.InventoryGroup, 'TitanRPG');
				Log("", 'TitanRPG');
			
				for(i = 0; i < 2; i++)
				{
					WF = W.GetFireMode(i);
					if(WF != None)
					{
						Log("WeaponFire[" $ i $ "] = " $ WF.class, 'TitanRPG');
						Log("AmmoClass = " $ WF.AmmoClass, 'TitanRPG');
						if(InstantFire(WF) != None)
						{
							Log("DamageType = "$ InstantFire(WF).DamageType, 'TitanRPG');
						}
						else if(ProjectileFire(WF) != None)
						{
							Log("ProjectileClass = " $WF.ProjectileClass, 'TitanRPG');
							Log("DamageType = " $WF.ProjectileClass.default.MyDamageType, 'TitanRPG');
						}
						Log("", 'TitanRPG');			
					}
				}
			}
		}
		else if(Args[0] ~= "vehicleinfo")
		{
			V = Vehicle(Sender.Pawn);
			if(V != None)
			{
				Log("VehicleInfo:", 'TitanRPG');
				Log("Class = " $ V.class, 'TitanRPG');
				Log("HealthMax = " $ V.HealthMax, 'TitanRPG');
				Log("", 'TitanRPG');
			
				OV = ONSVehicle(V);
				if(OV != None)
				{
					for(i = 0; i < OV.DriverWeapons.length; i++)
					{
						Log("DriverWeapons[" $ i $ "] = " $ OV.DriverWeapons[i].WeaponClass, 'TitanRPG');
						Log("DamageType = " $ OV.DriverWeapons[i].WeaponClass.default.DamageType, 'TitanRPG');
						
						Log("ProjectileClass = " $ OV.DriverWeapons[i].WeaponClass.default.ProjectileClass, 'TitanRPG');
						if(OV.DriverWeapons[i].WeaponClass.default.ProjectileClass != None)
							Log("ProjectileClass - DamageType = " $ OV.DriverWeapons[i].WeaponClass.default.ProjectileClass.default.MyDamageType, 'TitanRPG');
							
						Log("AltFireProjectileClass = " $ OV.DriverWeapons[i].WeaponClass.default.AltFireProjectileClass, 'TitanRPG');
						if(OV.DriverWeapons[i].WeaponClass.default.AltFireProjectileClass != None)
							Log("AltFireProjectileClass - DamageType = " $ OV.DriverWeapons[i].WeaponClass.default.AltFireProjectileClass.default.MyDamageType, 'TitanRPG');
							
						Log("", 'TitanRPG');
					}
					
					for(i = 0; i < OV.PassengerWeapons.length; i++)
					{
						OWP = OV.PassengerWeapons[i].WeaponPawnClass;
						Log("WeaponPawns[" $ i $ "] = " $ OWP, 'TitanRPG');

						Log("GunClass = " $ OWP.default.GunClass, 'TitanRPG');
						Log("DamageType = " $ OWP.default.GunClass.default.DamageType, 'TitanRPG');
					
						Log("ProjectileClass = " $ OWP.default.GunClass.default.ProjectileClass, 'TitanRPG');
						if(OWP.default.GunClass.default.ProjectileClass != None)
							Log("ProjectileClass - DamageType = " $ OWP.default.GunClass.default.ProjectileClass.default.MyDamageType, 'TitanRPG');
						
						Log("AltFireProjectileClass = " $ OWP.default.GunClass.default.AltFireProjectileClass, 'TitanRPG');
						if(OWP.default.GunClass.default.AltFireProjectileClass != None)
							Log("AltFireProjectileClass - DamageType = " $ OWP.default.GunClass.default.AltFireProjectileClass.default.MyDamageType, 'TitanRPG');
						
						Log("", 'TitanRPG');
					}
				}
			}
		}
		else if(Args[0] ~= "inventory" && Sender.Pawn != None)
		{
			Log("Inventory of" @ Sender.Pawn $ ":", 'TitanRPG');
			for(Inv = Sender.Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
				Log("-" @ Inv, 'TitanRPG');

			Log("", 'TitanRPG');
		}
	}

	Super.Mutate(MutateString, Sender);
}

static function string GetSecondsText(int Amount)
{
	if(Amount == 1 || Amount == -1)
		return default.SecondTextSingular;
	else
		return default.SecondTextPlural;
}

function GetServerDetails(out GameInfo.ServerResponseLine ServerState)
{
	local GameInfo.KeyValuePair KVP;

	Super.GetServerDetails(ServerState);

	KVP.Key = "TitanRPG Version";
	
    if(Len(CustomVersion) > 0) {
        KVP.Value = CustomVersion;
    } else {
        KVP.Value = FriendlyName;
    }
    
	ServerState.ServerInfo[ServerState.ServerInfo.Length] = KVP;
}

defaultproperties
{
	bLevelCap=True
    MaxLevelReqExpPerLevel=0

	MinHumanPlayersForExp=0
	bAllowCheats=False
	MaxMonsters=1
	MaxTurrets=1
	MaxMines=8
    MaxTotems=1
	bAutoAdjustInvasionLevel=True
	InvasionAutoAdjustFactorMin=0.25
	InvasionAutoAdjustFactorMax=1.0
	bAverageAllPlayerLevels=False
	bShowMonsterLevel=False
	bFakeBotLevels=True
	WeaponGrantFrequency=1
	WeaponGrantLimit=10
	ArtifactGrantFrequency=1
	SaveDuringGameInterval=0
	StartingLevel=1
	StartingStatPoints=0
	PointsPerLevel=5
	LevelDiffExpGainDiv=100.00
	MaxLevelupEffectStacking=1
	SuperAmmoClasses(0)="XWeapons.RedeemerAmmo"
	SuperAmmoClasses(1)="XWeapons.BallAmmo"
	SuperAmmoClasses(2)="XWeapons.TransAmmo"
	bAddToServerPackages=True
	GroupName="TitanRPG"
	FriendlyName="TitanRPG 1.71 BETA" //also used in Server Browser
    CustomVersion=""
	Description="A unified and heavily improved version of UT2004RPG and DruidsRPG, featuring a lot of new content, multi-game support and fixes of many bugs and other problems."
	SecondTextSingular="second"
	SecondTextPlural="seconds"
}
