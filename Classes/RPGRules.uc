class RPGRules extends GameRules
	config(TitanRPG);

//for debugging, cba to code these up everytime, FALSE by default, can be toggled by "mutate damagelog"
var config bool bDamageLog;
var config bool bShowDamageNumbers;

var Sound DisgraceAnnouncement, EagleEyeAnnouncement;

var MutTitanRPG RPGMut;
var int PointsPerLevel;
var float LevelDiffExpGainDiv;
var bool bAwardedFirstBlood;

var bool bGameEnded;

//Kills
var class<DamageType> KillDamageType;

//These damage types are simply passed through without any ability, weapon magic or similar being able to scale it
var array<class<DamageType> > DirectDamageTypes;

//These damage types should not have UDamage applied
var array<class<DamageType> > NoUDamageTypes;

//Last weapon hit per victim pawn (players and monsters), so the killing blow credits the weapon that dealt it
var array<Pawn> LastHitVictims;
var array<Controller> LastHitAttackers;
var array<class<Weapon> > LastHitWeapons;

//Stock values for Ability_MaxAmmo. Class defaults are shared by every player, so each
//original is recorded once here (before any raise) rather than per ability instance
var array<class<Ammunition> > OrigAmmoClasses;
var array<int> OrigAmmoMax;
var array<class<Weapon> > OrigChargeClasses;
var array<int> OrigAmmoCharge0;
var array<int> OrigAmmoCharge1;

/*
	Experience Awards
*/

//Kills
var config float EXP_Frag, EXP_SelfFrag, EXP_TeamFrag, EXP_TypeKill;
var config float EXP_FirstBlood, EXP_KillingSpree[6], EXP_MultiKill[7];
var config float EXP_EndSpree, EXP_CriticalFrag;

//Special kills
var config float EXP_Telefrag, EXP_Headshot;

//Game events
var config float EXP_Win;

/*
	CTF
	EXP_FlagCapFirstTouch - EXP for whomever touched the flag first for the cap.
	EXP_FlagCapAssist - EXP for everyone who held the flag at a point during the cap.
	EXP_FlagCapFinal - EXP for whomever does the actual cap.
	
	EXP_ReturnFriendlyFlag - Return flag which was close to the own base.
	EXP_ReturnEnemyFlag - Return flag which was far from the own base.
	EXP_FlagDenial - Return flag which was very close to the enemy base.
*/
var config float EXP_FlagCapFirstTouch, EXP_FlagCapAssist, EXP_FlagCapFinal;
var config float EXP_ReturnFriendlyFlag, EXP_ReturnEnemyFlag, EXP_FlagDenial;

/*
	BR
	EXP_BallScoreAssist - EXP for everyone who held the ball at a point during the score.
	EXP_BallThrownFinal - EXP for whomever fired the ball into the goal.
	EXP_BallCapFinal - EXP for whomever jumps through the goal.
*/
var config float EXP_BallThrownFinal, EXP_BallCapFinal, EXP_BallScoreAssist;

/*
	DOM
	EXP_DOMScore - EXP for whomever touched the point in the first place.
*/
var config float EXP_DOMScore;

//ONS
var config float EXP_HealPowernode, EXP_ConstructPowernode;
var config float EXP_DestroyPowercore;
var config float EXP_DestroyPowernode, EXP_DestroyConstructingPowernode;

//AS
var config float EXP_ObjectiveCompleted;

//TODO: AS events, DOM events

//Misc
var config float EXP_VehicleRepair; //EXP for repairing 1 "HP"

/*
	EXP_Assist - Will be multiplied by the relative time assisted.
*/
var config float EXP_Assist;

//TitanRPG
var config float EXP_Healing; //default damage multiplier for healing teammates (LM will scale this)
var config float EXP_TeamBooster; //EXP per second per healed player

//Multipliers
var config float EXPMul_DestroyVehicle; //you get the XP of a normal kill multiplied by this value
var config float EXPMul_SummonKill; //you get the XP of a normal kill multiplied by this value

//Awards
var config float EXP_HeadHunter, EXP_ComboWhore, EXP_FlakMonkey, EXP_RoadRampage;
var config float EXP_Daredevil;

//Combos
struct ComboReward {
    var string ComboClass;
    var float Exp;
};

var config array<ComboReward> EXP_Combo;

static function RPGRules Instance(LevelInfo Level)
{
	local GameRules Rules;

	for(Rules = Level.Game.GameRulesModifiers; Rules != None; Rules = Rules.NextGameRules)
	{
		if(RPGRules(Rules) != None)
			return RPGRules(Rules);
	}
	return None;
}

event PostBeginPlay()
{
	bGameEnded = false;
	SetTimer(Level.TimeDilation, true);

	Super.PostBeginPlay();
}

event Destroyed()
{
	RestoreStockAmmo();
	Super.Destroyed();
}

function int GetOriginalAmmoMax(class<Ammunition> AmmoClass)
{
	local int i;

	for(i = 0; i < OrigAmmoClasses.Length; i++)
	{
		if(OrigAmmoClasses[i] == AmmoClass)
			return OrigAmmoMax[i];
	}

	OrigAmmoClasses[OrigAmmoClasses.Length] = AmmoClass;
	OrigAmmoMax[OrigAmmoMax.Length] = AmmoClass.default.MaxAmmo;
	return AmmoClass.default.MaxAmmo;
}

function int GetOriginalAmmoCharge(class<Weapon> WeaponClass, int Mode)
{
	local int i;

	for(i = 0; i < OrigChargeClasses.Length; i++)
	{
		if(OrigChargeClasses[i] == WeaponClass)
		{
			if(Mode == 0)
				return OrigAmmoCharge0[i];
			return OrigAmmoCharge1[i];
		}
	}

	OrigChargeClasses[OrigChargeClasses.Length] = WeaponClass;
	OrigAmmoCharge0[OrigAmmoCharge0.Length] = WeaponClass.default.AmmoCharge[0];
	OrigAmmoCharge1[OrigAmmoCharge1.Length] = WeaponClass.default.AmmoCharge[1];
	return WeaponClass.default.AmmoCharge[Mode];
}

function RestoreStockAmmo()
{
	local int i;

	for(i = 0; i < OrigAmmoClasses.Length; i++)
	{
		if(OrigAmmoClasses[i] != None && OrigAmmoClasses[i].default.MaxAmmo > OrigAmmoMax[i])
			OrigAmmoClasses[i].default.MaxAmmo = OrigAmmoMax[i];
	}

	for(i = 0; i < OrigChargeClasses.Length; i++)
	{
		if(OrigChargeClasses[i] != None)
		{
			if(OrigChargeClasses[i].default.AmmoCharge[0] > OrigAmmoCharge0[i])
				OrigChargeClasses[i].default.AmmoCharge[0] = OrigAmmoCharge0[i];
			if(OrigChargeClasses[i].default.AmmoCharge[1] > OrigAmmoCharge1[i])
				OrigChargeClasses[i].default.AmmoCharge[1] = OrigAmmoCharge1[i];
		}
	}

	OrigAmmoClasses.Length = 0;
	OrigAmmoMax.Length = 0;
	OrigChargeClasses.Length = 0;
	OrigAmmoCharge0.Length = 0;
	OrigAmmoCharge1.Length = 0;
}

//checks if the player that owns the specified RPGStatsInv is linked up to anybody and if so shares Amount EXP
//equally between them, otherwise gives it all to the lone player
static function ShareExperience(RPGPlayerReplicationInfo InstigatorRPRI, float Amount)
{
	local LinkGun Head, Link;
	local Controller C;
	local RPGPlayerReplicationInfo RPRI;
	local array<RPGPlayerReplicationInfo> Links;
	local int i;
	
	if(Amount == 0)
		return;
	
	if(InstigatorRPRI.Controller.Pawn == None || InstigatorRPRI.Controller.Pawn.Weapon == None)
	{
		//dead or has no weapon, so can't be linked up
		InstigatorRPRI.AwardExperience(Amount);
	}
	else
	{
		Head = LinkGun(InstigatorRPRI.Controller.Pawn.Weapon);
		if(Head == None)
		{
			// Instigator is not using a Link Gun
			InstigatorRPRI.AwardExperience(Amount);
		}
		else
		{
			//create a list of everyone that should share the EXP
			Links[0] = InstigatorRPRI;
			for(C = InstigatorRPRI.Level.ControllerList; C != None; C = C.NextController)
			{
				if(C.Pawn != None && C.Pawn.Weapon != None)
				{
					Link = LinkGun(C.Pawn.Weapon);
					if(Link != None && Link.LinkedTo(Head))
					{
						RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
						if(RPRI != None)
							Links[Links.length] = RPRI;
					}
				}
			}
			
			// share the experience among the linked players
			Amount /= float(Links.Length);
			for(i = 0; i < Links.Length; i++)
				Links[i].AwardExperience(Amount);
		}
	}
}

/**
	SCORE OBJECTIVE
*/
function ScoreObjective(PlayerReplicationInfo Scorer, int Score) {
    Super.ScoreObjective(Scorer, Score);
}

// calculate how much exp does a player get for killing another player 1of a certain level
function float GetKillEXP(RPGPlayerReplicationInfo KillerRPRI, RPGPlayerReplicationInfo KilledRPRI, optional float Multiplier)
{
	local float XP;
	local float Diff;
	
	if(KilledRPRI != None)
	{
		Diff = FMax(0, KilledRPRI.RPGLevel - KillerRPRI.RPGLevel);
		//Log("Level difference is" @ Diff, 'GetKillEXP');
		
		if(Diff > 0)
		{
			Diff = (Diff * Diff) / LevelDiffExpGainDiv;
			//Log("Post processed difference value is" @ Diff, 'GetKillEXP');
		}
		
		//cap gained exp to enough to get to Killed's level
		if(KilledRPRI.RPGLevel - KillerRPRI.RPGLevel > 0 && Diff > (KilledRPRI.RPGLevel - KillerRPRI.RPGLevel) * KilledRPRI.NeededExp)
		{
			Diff = (KilledRPRI.RPGLevel - KillerRPRI.RPGLevel) * KilledRPRI.NeededExp;
			//Log("Capped difference value is" @ Diff, 'GetKillEXP');
		}
		
		Diff = float(int(Diff)); //round

		if(Multiplier > 0)
		{
			Diff *= Multiplier;
			//Log("Difference value multiplied by" @ Multiplier @ "is" @ Diff, 'GetKillEXP');
		}
	}
	
	XP = FMax(EXP_Frag, Diff); //at least EXP_Frag
	
	//Log("Final XP:" @ XP, 'GetKillEXP');
	return XP;
}

/***************************************************
****************** SCORE KILL **********************
***************************************************/
function ScoreKill(Controller Killer, Controller Killed)
{
	local int x;
	local Inventory Inv, NextInv;
	local vector TossVel, U, V, W;
	local Pawn KillerPawn, KilledPawn;
	local RPGPlayerReplicationInfo KillerRPRI, KilledRPRI;
    local TeamPlayerReplicationInfo KillerPRI;
	local class<Weapon> KillWeaponType, KillCreditWeapon;
	
	Super.ScoreKill(Killer, Killed);
	
	//Nobody was killed...
	if(Killed == None)
		return;
	
	//Get Pawns
	if(Killer != None)
		KillerPawn = Killer.Pawn;

	KilledPawn = Killed.Pawn;
	KillCreditWeapon = TakeLastHitWeapon(KilledPawn, Killer);
	
	//Drop artifacts
	if(KilledPawn != None)
	{
		Inv = KilledPawn.Inventory;
		while(Inv != None)
		{
			NextInv = Inv.Inventory;
			if(Inv.IsA('RPGArtifact'))
			{
				TossVel = Vector(KilledPawn.GetViewRotation());
				TossVel = TossVel * ((KilledPawn.Velocity dot TossVel) + 500) + Vect(0,0,200);
				TossVel += VRand() * (100 + Rand(250));
				Inv.Velocity = TossVel;
				KilledPawn.GetAxes(KilledPawn.Rotation, U, V, W);
				Inv.DropFrom(KilledPawn.Location + 0.8 * KilledPawn.CollisionRadius * U - 0.5 * KilledPawn.CollisionRadius * V);
			}
			Inv = NextInv;
		}
	}
	
	//Get RPRIs
    if(Killer != None) {
        KillerPRI = TeamPlayerReplicationInfo(Killer.PlayerReplicationInfo);
    }
    
	KillerRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killer);
	KilledRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killed);
	
	//Suicide / Self Kill
	if(Killer == Killed)
	{
		if(KillerRPRI != None)
			KillerRPRI.AwardExperience(EXP_SelfFrag);
		
		return;
	}
	
	//Team kill
	if(Killed.SameTeamAs(Killer))
	{
		if(KillerRPRI != None)
			KillerRPRI.AwardExperience(EXP_TeamFrag);
		
		return;
	}
	
	if(Killer != None)
	{
		if(
            Killer.IsA('FriendlyMonsterController') ||
            Killer.IsA('FriendlyTurretController') ||
            Killer.IsA('RPGTotemController')
        )
		{
			//A summoned monster or constructed turret or totem killed something
			if(Killer.IsA('FriendlyMonsterController'))
			{
				if(KillerPawn != None && FriendlyMonsterController(Killer).MasterRPRI != None)
				{
					FriendlyMonsterController(Killer).MasterRPRI.AddMonsterKill(class<Monster>(KillerPawn.Class));
					FriendlyMonsterController(Killer).MasterRPRI.AddMonsterCandidateKill(class<Monster>(KillerPawn.Class));
					FriendlyMonsterController(Killer).UpdateMonsterTier();
				}

				Killer = FriendlyMonsterController(Killer).Master;
				RegisterWeaponKill(Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, class'DummyWeapon_Monster');
				
				if(Killer.IsA('PlayerController') && Killed.PlayerReplicationInfo != None)
					PlayerController(Killer).ReceiveLocalizedMessage(class'FriendlyMonsterKillerMessage',, Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, KillerPawn);
			}
			else if(Killer.IsA('FriendlyTurretController'))
			{
				Killer = FriendlyTurretController(Killer).Master;
				RegisterWeaponKill(Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, class'DummyWeapon_Turret');

				if(Killer.IsA('PlayerController') && Killed.PlayerReplicationInfo != None)
					PlayerController(Killer).ReceiveLocalizedMessage(class'FriendlyTurretKillerMessage',, Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, KillerPawn);
			}
            else if(Killer.IsA('RPGTotemController'))
			{
				Killer = RPGTotemController(Killer).Master;
				RegisterWeaponKill(Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, class'DummyWeapon_Totem');

				if(Killer.IsA('PlayerController') && Killed.PlayerReplicationInfo != None)
					PlayerController(Killer).ReceiveLocalizedMessage(class'TotemKillerMessage',, Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, KillerPawn);
			}
			
			//Award experience
			KillerRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killer);
			if(KillerRPRI != None)
				KillerRPRI.AwardExperience(GetKillEXP(KillerRPRI, KilledRPRI, EXPMul_SummonKill));
			
			//Add legitimate score
			if(Killer.PlayerReplicationInfo != None)
			{
				Killer.PlayerReplicationInfo.Score += 1.0f;
                
                //If this is TDM, give the team a point too
                if(
                    Level.Game.IsA('TeamGame') &&
                    TeamGame(Level.Game).bScoreTeamKills &&
                    Killer.PlayerReplicationInfo.Team != None
                ) {
                    Killer.PlayerReplicationInfo.Team.Score += 1.0f;
                }
				
				if(Level.Game.MaxLives > 0)
					Level.Game.CheckScore(Killer.PlayerReplicationInfo); //possibly win the match
			}
			
			return;
		}
		else
		{
			if(Killer.PlayerReplicationInfo != None && ClassIsChildOf(KillDamageType, class'RPGDamageType')) {
				KillWeaponType = class<RPGDamageType>(KillDamageType).default.StatWeapon;
				if(KillWeaponType != None)
					RegisterWeaponKill(Killer.PlayerReplicationInfo, Killed.PlayerReplicationInfo, KillWeaponType);
			}
		
			if(KillerRPRI != None)
			{
				/*
					ADRENALINE ADJUSTMENT
				*/
				if(KillDamageType == class'DamTypeLightningRod') //TODO: make generic?
					Killer.Adrenaline = KillerRPRI.AdrenalineBeforeKill;

				/*
					WEAPON PROFICIENCY (persistent; AddWeaponKill ignores players without the ability)
					Credits the weapon that dealt the killing blow; artifact damage types are not weapon kills
				*/
				if(KillWeaponType == None && KillCreditWeapon != None)
				{
					KillerRPRI.AddWeaponKill(KillCreditWeapon);
					KillerRPRI.AddSpawnKill(KillCreditWeapon); //ranks Denial's saved weapons
				}
			
				/*
					EXPERIENCE
				*/
				
				//Kill
				if(!Killed.IsA('Bot') || RPGMut.GameSettings.bExpForKillingBots)
					ShareExperience(KillerRPRI, GetKillEXP(KillerRPRI, KilledRPRI));
				
				//Type kill
				if(Killed.IsA('PlayerController') && PlayerController(Killed).bIsTyping)
				{
					KillerRPRI.AwardExperience(EXP_TypeKill);
				}
				
				//Translocator kill
				if(KillDamageType == class'DamTypeTeleFrag')
				{
					KillerRPRI.AwardExperience(EXP_Telefrag);
				}
				
				//Head shot
				if(ClassIsChildOf(KillDamageType, class'DamTypeSniperHeadShot') || ClassIsChildOf(KillDamageType, class'DamTypeClassicHeadshot'))
				{
					KillerRPRI.AwardExperience(EXP_HeadShot);
                    
                    if(KillerPRI.headcount == 15) {
                        KillerRPRI.AwardExperience(EXP_HeadHunter);
                    }
				}
                
                //Flak Money
                if(ClassIsChildOf(KillDamageType, class'DamTypeFlakChunk') && KillerPRI.flakcount == 15) {
					KillerRPRI.AwardExperience(EXP_FlakMonkey);
                }
                
                //Combo Whore
                if(ClassIsChildOf(KillDamageType, class'DamTypeShockCombo') && KillerPRI.combocount == 15) {
					KillerRPRI.AwardExperience(EXP_ComboWhore);
                }
                
                //Road Rampage
                if(ClassIsChildOf(KillDamageType, class'DamTypeRoadkill') && KillerPRI.ranovercount == 10) {
					KillerRPRI.AwardExperience(EXP_RoadRampage);
                }
				
				//Multi kill
				if(Killer.IsA('UnrealPlayer') && UnrealPlayer(Killer).MultiKillLevel > 0)
				{
					KillerRPRI.AwardExperience(EXP_MultiKill[Min(UnrealPlayer(Killer).MultiKillLevel, ArrayCount(EXP_MultiKill) - 1)]);
				}
			
				//Spree
				if(
					UnrealPawn(Killer.Pawn) != None &&
					UnrealPawn(Killer.Pawn).spree > 0 &&
					UnrealPawn(Killer.Pawn).spree % 5 == 0
				)
				{
					KillerRPRI.AwardExperience(EXP_KillingSpree[Min(UnrealPawn(Killer.Pawn).spree / 5, ArrayCount(EXP_KillingSpree) - 1)]);
				}
				
				//First blood
				if(
					Killer.PlayerReplicationInfo.Kills == 1 &&
					TeamPlayerReplicationInfo(Killer.PlayerReplicationInfo).bFirstBlood
				)
				{
					KillerRPRI.AwardExperience(EXP_FirstBlood);
				}
				
				//End spree
				if(
					UnrealPawn(Killed.Pawn) != None &&
					UnrealPawn(Killed.Pawn).spree > 4
				)
				{
					KillerRPRI.AwardExperience(EXP_EndSpree);
				}
				
				//Kill flag carrier
				if(Level.Game.IsA('TeamGame') && TeamGame(Level.Game).CriticalPlayer(Killed)) {
					KillerRPRI.AwardExperience(EXP_CriticalFrag);
				}
				
				//Notify killer's abilities
				for(x = 0; x < KillerRPRI.Abilities.length; x++)
				{
					if(!KillerRPRI.Abilities[x].bAllowed)
						continue;
					if(Ability_WeaponProficiency(KillerRPRI.Abilities[x]) != None)
						Ability_WeaponProficiency(KillerRPRI.Abilities[x]).ScoreWeaponKill(Killed, KillCreditWeapon);
					else
						KillerRPRI.Abilities[x].ScoreKill(Killed, KillDamageType);
				}
			}
		}
	}

	if(KilledRPRI != None)
	{
		//Notify victim's abilities
		for(x = 0; x < KilledRPRI.Abilities.length; x++)
		{
			if(KilledRPRI.Abilities[x].bAllowed)
				KilledRPRI.Abilities[x].Killed(Killer, KillDamageType);
		}
	}
}

//Returns the Monster behind a pawn: the pawn itself, or the monster driving
//a vehicle-based monster. Returns None for anything else.
function Monster GetMonsterPawn(Pawn P)
{
	if(Vehicle(P) != None)
		return Monster(Vehicle(P).Driver);

	return Monster(P);
}

//Get exp for damage
function float GetDamageEXP(int Damage, Pawn InstigatedBy, Pawn Injured)
{
	local Monster M;

	Damage = Min(Damage, Injured.Health); //clamp to injured's health

	if(
		Damage <= 0 ||
		InstigatedBy == Injured ||
		InstigatedBy.Controller.SameTeamAs(Injured.Controller)
	)
	{
		return 0;
	}
	
	M = GetMonsterPawn(Injured);
	if(M != None)
		return RPGMut.GameSettings.ExpForDamageScale * (float(Damage) / Injured.HealthMax) * float(M.ScoringValue);
	
	return 0;
}

//True if one of the weapon's fire modes deals this damage type
function bool FireModesUseDamageType(Weapon W, class<DamageType> DamageType)
{
	local WeaponFire WF;
	local int i;

	for(i = 0; i < W.NUM_FIRE_MODES; i++)
	{
		WF = W.GetFireMode(i);
		if(WF == None)
			continue;
		if(WF.IsA('InstantFire') && InstantFire(WF).DamageType == DamageType)
			return true;
		if(WF.ProjectileClass != None && WF.ProjectileClass.default.MyDamageType == DamageType)
			return true;
	}
	return false;
}

//Weapon class credited with a hit. A held wrapper that did not fire the damage (DualWield's container) is replaced by the hand that did, never by the container itself
function class<Weapon> GetHitWeaponClass(Pawn Other, Weapon W, class<DamageType> DamageType)
{
	local Inventory Inv;
	local RPGPlayerReplicationInfo Stats;

	if(W == None)
		return None;
	if(W.IsA('dw_DualWeapon'))
	{
		if(Other != None)
			Stats = class'RPGPlayerReplicationInfo'.static.GetFor(Other.Controller);
		return class'Ability_WeaponProficiency'.static.DualHandClass(W, DamageType, Stats);
	}
	if(Other == None || FireModesUseDamageType(W, DamageType))
		return W.class;

	for(Inv = Other.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		if(Inv != W && Weapon(Inv) != None && FireModesUseDamageType(Weapon(Inv), DamageType))
			return Weapon(Inv).class;
	}
	return W.class;
}

//ChaosGuns turret damage types, matched by name so TitanRPG does not depend on ChaosGuns
function bool IsTurretDamage(class<DamageType> DamageType)
{
	local name N;

	N = DamageType.Name;
	return N == 'DamTypeTurretRocket' || N == 'DamTypeTurretBullet' || N == 'DamTypeTurretExplode';
}

//Get pawn's weapon for the given damage type
//DualWield: a projectile fired by a copy keeps crediting that copy until it is gone
function Weapon GetCopyProjectileWeapon(Pawn Other, class<DamageType> DamageType, vector HitLocation)
{
	local RPGBase WM, Best;
	local float D, BestDist;

	BestDist = -1;
	foreach Other.ChildActors(class'RPGBase', WM)
	{
		D = WM.ProjectileDistance(DamageType, HitLocation);
		if(D >= 0 && (Best == None || D < BestDist))
		{
			Best = WM;
			BestDist = D;
		}
	}

	if(Best == None)
		return None;
	return Best.GetWeapon();
}

//Get pawn's weapon for the given damage type
function Weapon GetDamageWeapon(Pawn Other, class<DamageType> DamageType, optional vector HitLocation)
{
	local class<Weapon> WClass;
	local Inventory Inv;
	local Weapon CopyWeapon;
	
	if(Other != None)
	{
		CopyWeapon = GetCopyProjectileWeapon(Other, DamageType, HitLocation);
		if(CopyWeapon != None)
			return CopyWeapon;
	}
	
	if(ClassIsChildOf(DamageType, class'WeaponDamageType'))
	{
        if(Other.IsA('Vehicle')) {
            //whoever fired this might have just entered a vehicle
            Other = Vehicle(Other).Driver;
        }
    
		//DualWield: while a gun in the container fires, its hits are its own (its RPG modifier applies to it)
		if(class'RPGBase'.default.FiringSubWeapon != None)
			return class'RPGBase'.default.FiringSubWeapon;
    
		WClass = class<WeaponDamageType>(DamageType).default.WeaponClass;
		
		//for most cases, checking the currently held weapon will suffice
		if(Other != None && Other.Weapon != None && ClassIsChildOf(Other.Weapon.class, WClass))
			return Other.Weapon;
		
				//FIX (DMN/custom weapons): DMN weapons SHARE DamageTypes across
		//classes (e.g. DamTypeDMNWeapon.WeaponClass=SMG1Weap is used by
		//SMG3, AR2, etc.), so the held weapon may not be a child of WClass
		//even though it FIRED this DamageType. If the held weapon has a
		//fire mode whose DamageType matches, it IS the shooter - return it
		//BEFORE falling back to an inventory class match (which would
		//misattribute the damage to the wrong weapon and make the modifier
		//look up the wrong gun).
		if(Other != None && Other.Weapon != None && FireModesUseDamageType(Other.Weapon, DamageType))
			return Other.Weapon;
		
		//if not, browse the inventory
		if(Other != None) {
			for(Inv = Other.Inventory; Inv != None; Inv = Inv.Inventory)
			{
				if(Inv == Other.Weapon)
					continue; //already checked
				
				if(ClassIsChildOf(Inv.class, WClass))
					return Weapon(Inv);
			}
		}
	}
	
	//FIX (custom weapons): fall back to the held weapon so weapon modifiers
	//apply even when a custom DamageType does not extend WeaponDamageType or
	//does not set WeaponClass. Environmental damage is unaffected because it
	//has no pawn instigator, so NetDamage never reaches this for the attacker.
	if(Other != None && Other.Weapon != None)
		return Other.Weapon;
	
	return None;
}

function bool CheckScore(PlayerReplicationInfo Scorer) {
    return Super.CheckScore(Scorer);
}

/***************************************************
****************** NET DAMAGE **********************
***************************************************/
function int FindLastHit(Pawn Victim)
{
	local int i;

	for(i = 0; i < LastHitVictims.Length; i++)
	{
		if(LastHitVictims[i] == Victim)
			return i;
	}
	return -1;
}

function RemoveLastHit(int i)
{
	LastHitVictims.Remove(i, 1);
	LastHitAttackers.Remove(i, 1);
	LastHitWeapons.Remove(i, 1);
}

function RecordLastHit(Pawn Victim, Controller Attacker, class<Weapon> WeaponClass)
{
	local int i;

	i = FindLastHit(Victim);
	if(i == -1)
	{
		//Entries for victims that never reach ScoreKill are dropped oldest-first
		if(LastHitVictims.Length >= 64)
			RemoveLastHit(0);

		i = LastHitVictims.Length;
		LastHitVictims.Length = i + 1;
		LastHitAttackers.Length = i + 1;
		LastHitWeapons.Length = i + 1;
		LastHitVictims[i] = Victim;
	}
	LastHitAttackers[i] = Attacker;
	LastHitWeapons[i] = WeaponClass;
}

//Returns the weapon of the last hit on Victim only if Killer made that hit, and forgets the hit either way
function class<Weapon> TakeLastHitWeapon(Pawn Victim, Controller Killer)
{
	local int i;
	local class<Weapon> WeaponClass;

	if(Victim == None)
		return None;

	i = FindLastHit(Victim);
	if(i == -1)
		return None;

	if(LastHitAttackers[i] == Killer)
		WeaponClass = LastHitWeapons[i];

	RemoveLastHit(i);
	return WeaponClass;
}

function int NetDamage(int OriginalDamage, int Damage, pawn injured, pawn instigatedBy, vector HitLocation, out vector Momentum, class<DamageType> DamageType)
{
	local int Dealt;

	Dealt = ProcessNetDamage(OriginalDamage, Damage, injured, instigatedBy, HitLocation, Momentum, DamageType);

	if(instigatedBy != None)
		SpawnDamageNumber(Dealt, injured, instigatedBy.Controller);

	return Dealt;
}

//Floating damage number for a player hitting an Invasion monster. Also used by effects that change Health directly.
function SpawnDamageNumber(int Amount, pawn injured, Controller InstigatorC)
{
	local vector Spot;
	local RPGDamageText DamageText;
	local Monster M;

	M = GetMonsterPawn(injured);
	if(!bShowDamageNumbers || Amount <= 0 || M == None || MonsterController(M.Controller) == None || FriendlyMonsterController(M.Controller) != None || PlayerController(InstigatorC) == None)
		return;

	Spot = injured.Location + vect(0,0,1) * injured.CollisionHeight;

	DamageText = Spawn(class'RPGDamageText', InstigatorC,, Spot);
	if(DamageText != None)
	{
		DamageText.Amount = Amount;
		DamageText.Spot = Spot;
		DamageText.Victim = injured;
		DamageText.bDebugLog = bDamageLog;
		if(bDamageLog)
			Log("Spawned damage number" @ Amount @ "for" @ InstigatorC.PlayerReplicationInfo.PlayerName @ "at" @ Level.TimeSeconds, 'RPGDamage');
	}
}

function int ProcessNetDamage(int OriginalDamage, int Damage, pawn injured, pawn instigatedBy, vector HitLocation, out vector Momentum, class<DamageType> DamageType)
{
	local RPGWeaponModifier WM;
	local Controller injuredController, instigatorController, MasterC;
	local RPGPlayerReplicationInfo injuredRPRI, instigatorRPRI;
	local Ability_MonsterProficiency MP;
	local Inventory Inv;
	local Weapon W;
	local class<Weapon> HitGun;
	local Ability_WeaponProficiency WP;
	local int x;
	local bool bFriendlyMonsterProtected;
	local Monster InjuredMonster, InstigatingMonster;
	local Effect_Weaken WeakenEffect;

	if(bDamageLog)
	{
		Log("BEGIN", 'RPGDamage');
		Log("OriginalDamage =" @ OriginalDamage, 'RPGDamage');
		Log("Damage =" @ Damage, 'RPGDamage');
		Log("injured =" @ injured, 'RPGDamage');
		Log("instigatedBy =" @ instigatedBy, 'RPGDamage');
		Log("HitLocation =" @ HitLocation, 'RPGDamage');
		Log("Momentum =" @ Momentum, 'RPGDamage');
		Log("DamageType =" @ DamageType, 'RPGDamage');
		Log("---", 'RPGDamage');
	}

	/*
		FRIENDLY MONSTERS - a TitanRPG pet must never be damageable by the
		player who summoned it or by any invasion teammate. The game's own
		same-team check only zeroes damage when BOTH pawns report a valid
		team - and InvasionPro players end up with PRI.Team == None (and
		therefore GetTeamNum() == 255) after spectating, which silently
		skips that check and lets pets get shredded by their own side.
		This gate is authoritative: it runs for every damage event through
		the GameRules chain, regardless of game type or FriendlyFireScale.
	*/
	if(
		injured != None &&
		injured.Controller != None &&
		FriendlyMonsterController(injured.Controller) != None &&
		instigatedBy != None &&
		instigatedBy != injured &&
		instigatedBy.Controller != None
	)
	{
		MasterC = FriendlyMonsterController(injured.Controller).Master;
		if(
			MasterC != None &&
			(
				instigatedBy.Controller == MasterC ||
				instigatedBy.Controller.SameTeamAs(MasterC) ||
				(
					Invasion(Level.Game) != None &&
					(
						PlayerController(instigatedBy.Controller) != None ||
						Bot(instigatedBy.Controller) != None
					)
				)
			)
		)
		{
			if(bDamageLog)
				Log("Friendly monster " $ injured $ " protected from " $ instigatedBy $ " (" $ instigatedBy.Controller $ ")", 'RPGDamage');

			Damage = 0;
			Momentum = vect(0, 0, 0);
			bFriendlyMonsterProtected = true;

			// NOTE: deliberately do NOT return here. The rest of NetDamage
			// runs the weapon modifier / artifact / ability pipeline, and
			// the medic/heal gun applies its heal THERE (Effect_Heal is
			// created from OriginalDamage in AdjustTargetDamage, with the
			// damage itself zeroed for teammates). Returning early would
			// silently break healing friendly monsters. Instead we set a
			// flag and re-assert the zero at the end of this function so
			// nothing in the pipeline can re-add damage (e.g. the Invasion
			// auto-adjustment safety net turns any monster damage <= 0
			// into 1, which was making pets take 1 damage per friendly hit).
		}
	}

	//Filter UDamage
	if(
		class'Util'.static.InArray(DamageType, NoUDamageTypes) >= 0 &&
		instigatedBy != None &&
		instigatedBy.HasUDamage()
	)
	{
		OriginalDamage /= 2;
		Damage /= 2;

		if(bDamageLog)
		{
			Log("This damage type should not have UDamage applied!", 'RPGDamage');
			Log("-> OriginalDamage = " $ OriginalDamage, 'RPGDamage');
			Log("-> Damage = " $ Damage, 'RPGDamage');
		}
	}

	//Direct damage types
	if(class'Util'.static.InArray(DamageType, DirectDamageTypes) >= 0)
	{
		if(bDamageLog)
		{
			Log("This is a direct damage type and will not be processed further by RPG.", 'RPGDamage');
			Log("END", 'RPGDamage');
		}
		
		return Super.NetDamage(OriginalDamage, Damage, injured, instigatedBy, HitLocation, Momentum, DamageType); //pass-through
	}
	
	//Let other rules modify damage
	Damage = Super.NetDamage(OriginalDamage, Damage, injured, instigatedBy, HitLocation, Momentum, DamageType);

	//InvasionProMod.ReduceDamage never applies the attacker's DamageScaling (stock DeathMatch applies it
	//after the GameRules chain), so Red pills, UDamage and Triple Damage need it applied here.
	//Not applied on other game types, to avoid counting it twice.
	if(InvasionPro(Level.Game) != None && instigatedBy != None && instigatedBy.DamageScaling != 1.0)
		Damage = Damage * instigatedBy.DamageScaling;
	
	if(bDamageLog)
		Log("After Super call: Damage =" @ Damage $ ", Momentum =" @ Momentum, 'RPGDamage');
	
	//Get info
	
	//TODO: Friendly monster / turret
	//TODO: Vehicles
	
	injuredController = injured.Controller;
	injuredRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(injuredController);

	if(instigatedBy != None)
	{
		instigatorController = instigatedBy.Controller;
		instigatorRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(instigatorController);
	}
	
	if(bDamageLog)
	{
		Log("instigatorController =" @ instigatorController, 'RPGDamage');
		
		if(instigatorRPRI != None)
			Log("instigatorRPRI =" @ instigatorRPRI.RPGName, 'RPGDamage');
		else
			Log("instigatorRPRI = None");
	
		Log("injuredController =" @ injuredController, 'RPGDamage');
		
		if(injuredRPRI != None)
			Log("injuredRPRI =" @ injuredRPRI.RPGName, 'RPGDamage');
		else
			Log("injuredRPRI = None");
	}
	
	/*
		Invasion auto adjustment - with a big FIXME note...
		
		UT2004RPG solved this by treating a monster as another RPG character who spent half of his stat points on
		damage bonus and the other half on damage reduction.
	*/
	InjuredMonster = GetMonsterPawn(injured);
	InstigatingMonster = GetMonsterPawn(instigatedBy);

	if(RPGMut.bAutoAdjustInvasionLevel && (InjuredMonster != None || InstigatingMonster != None))
	{
		x = float(Damage);
		
		if(InstigatingMonster != None)
			Damage += x * RPGMut.GetMonsterDamageAdjustment(InstigatingMonster);
		
		if(InjuredMonster != None)
		{
			Damage -= x * RPGMut.GetMonsterDamageAdjustment(InjuredMonster);
			
			//FIX: safety net - even if the cap in MutTitanRPG.GetMonsterDamageAdjustment() is
			//misconfigured (0 or very high), a monster should never take
			//zero damage from this adjustment, let alone be healed by it
			if(Damage <= 0)
				Damage = 1;
		}
	}
	
	/*
		ACTIVE DAMAGE MODIFICATION
	*/
	if(instigatedBy != None)
	{
		W = GetDamageWeapon(instigatedBy, DamageType, HitLocation);
		
		if(bDamageLog)
			Log("DamageWeapon =" @ W, 'RPGDamage');

		//The gun that dealt this hit. Proficiency and the killing blow credit it, not whatever is held
		HitGun = None;
		if(W != None)
			HitGun = GetHitWeaponClass(instigatedBy, W, DamageType);

		//Remember the weapon that dealt this hit, so the killing blow credits it instead of whatever is held at death
		//Turret, lightning rod and crush (landing on a monster) hits record no weapon: their kills earn no weapon proficiency, and clear any earlier hit by the owner's gun
		if(Damage > 0 && (!ClassIsChildOf(DamageType, class'RPGDamageType') || ClassIsChildOf(DamageType, class'DamTypeLightningRod')))
		{
			if(IsTurretDamage(DamageType) || ClassIsChildOf(DamageType, class'DamTypeLightningRod') || ClassIsChildOf(DamageType, class'Crushed'))
				RecordLastHit(injured, instigatorController, None);
			else if(HitGun != None)
				RecordLastHit(injured, instigatorController, HitGun);
		}
		
		//Stock turret shots are credited to their owner, so the owner's held weapon modifier must not apply to them
		//Lightning rod/totem hits are not fired by the held weapon, so its magic must not apply to them either
		//Landing on a monster (crush) is not a shot either
		//Countershove/retaliation hits are reflected by a victim's ability, not dealt by the held weapon
		if(W != None && !IsTurretDamage(DamageType) && !ClassIsChildOf(DamageType, class'DamTypeLightningRod') && !ClassIsChildOf(DamageType, class'Crushed') && DamageType != class'DamTypeCounterShove' && DamageType != class'DamTypeRetaliation')
		{
			//Weapon modifier
			WM = class'RPGWeaponModifier'.static.GetFor(W);
			if(WM != None)
				WM.AdjustTargetDamage(Damage, OriginalDamage, injured, instigatedBy, HitLocation, Momentum, DamageType);
		}
		
		//Active artifacts
		for(Inv = instigatedBy.Inventory; Inv != None; Inv = Inv.Inventory)
		{
			if(Inv.IsA('RPGArtifact') && RPGArtifact(Inv).bActive)
				RPGArtifact(Inv).AdjustTargetDamage(Damage, OriginalDamage, injured, instigatedBy, HitLocation, Momentum, DamageType);
		}
		
		//Monster Proficiency: hits from a summoned monster use its master's tier bonus
		if(FriendlyMonsterController(instigatorController) != None && FriendlyMonsterController(instigatorController).MasterRPRI != None)
		{
			MP = Ability_MonsterProficiency(FriendlyMonsterController(instigatorController).MasterRPRI.GetOwnedAbility(class'Ability_MonsterProficiency'));
			if(MP != None)
				MP.AdjustMonsterDamage(Damage, instigatedBy);
		}

		//Abilities
		if(instigatorRPRI != None)
		{
			for(x = 0; x < instigatorRPRI.Abilities.length; x++)
			{
				if(instigatorRPRI.Abilities[x].bAllowed)
					instigatorRPRI.Abilities[x].AdjustTargetDamage(Damage, OriginalDamage, injured, instigatedBy, HitLocation, Momentum, DamageType);
			}

			//Weapon proficiency tier bonus uses the gun that dealt the hit, not the held weapon
			if(HitGun != None)
			{
				WP = Ability_WeaponProficiency(instigatorRPRI.GetOwnedAbility(class'Ability_WeaponProficiency'));
				if(WP != None)
					WP.AdjustHitDamage(Damage, HitGun);
			}
		}
	}
	
	/*
		PASSIVE DAMAGE MODIFICATION
	*/
	
	//Weapon modifier
	WM = class'RPGWeaponModifier'.static.GetFor(injured.Weapon);
	if(WM != None)
		WM.AdjustPlayerDamage(Damage, OriginalDamage, instigatedBy, HitLocation, Momentum, DamageType);
	
	//Active artifacts
	for(Inv = injured.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		if(Inv.IsA('RPGArtifact') && RPGArtifact(Inv).bActive)
			RPGArtifact(Inv).AdjustPlayerDamage(Damage, OriginalDamage, injured, instigatedBy, HitLocation, Momentum, DamageType);
	}
	
	//Abilities
	if(injuredRPRI != None)
	{
		for(x = 0; x < injuredRPRI.Abilities.length; x++)
		{
			if(injuredRPRI.Abilities[x].bAllowed)
				injuredRPRI.Abilities[x].AdjustPlayerDamage(Damage, OriginalDamage, injured, instigatedBy, HitLocation, Momentum, DamageType);
		}
	}

	//Weaken effect on the victim
	WeakenEffect = Effect_Weaken(class'Effect_Weaken'.static.GetFor(injured));
	if(WeakenEffect != None)
		WeakenEffect.AdjustPlayerDamage(Damage);

	/*
		FRIENDLY MONSTER HARD ZERO - re-assert the protection after the
		whole modification pipeline. Stages above (Invasion auto-adjustment
		safety net, other GameRules, weapon modifiers, abilities) may have
		re-added damage to the friendly monster, so clamp it back to zero
		before experience is awarded and the final value is returned.
	*/
	if(bFriendlyMonsterProtected)
	{
		Damage = 0;
		Momentum = vect(0, 0, 0);
	}
	
	/*
	*/
	
	//Experience
	if(instigatorRPRI != None)
	{
		ShareExperience(instigatorRPRI, GetDamageEXP(Damage, instigatedBy, Injured));
	}
	
	//Done
	if(bDamageLog)
	{
		Log("Final Damage =" @ Damage $ ", Momentum =" @ Momentum, 'RPGDamage');
		Log("END", 'RPGDamage');
	}
	return Damage;
}

//Stock weapons find ammo by parent class, so they would grab and change a child-class ammo instance (e.g. SWX.SWGGAmmo for MinigunAmmo)
function bool HasChildAmmoFor(Pawn P, class<Weapon> WC)
{
    local class<Ammunition> AmmoClass;
    local Inventory Inv;
    local int m;

    if(WC == None)
        return false;

    for(m = 0; m < 2; m++) {
        if(WC.default.FireModeClass[m] == None)
            continue;
        AmmoClass = WC.default.FireModeClass[m].default.AmmoClass;
        if(AmmoClass == None)
            continue;
        for(Inv = P.Inventory; Inv != None; Inv = Inv.Inventory) {
            if(Inv.Class != AmmoClass && ClassIsChildOf(Inv.Class, AmmoClass))
                return true;
        }
    }
    return false;
}

function bool OverridePickupQuery(Pawn Other, Pickup item, out byte bAllowPickup)
{
	local RPGPlayerReplicationInfo RPRI;
    local RPGWeaponPickupModifier WPM;
    local class<Ammunition> AmmoClass;
    local Weapon W;
    local array<Weapon> Weapons;
    local Inventory Inv;
    local float AmmoAmount;
    local class<RPGWeaponModifier> ModifierClass;
	local int x, ModifierLevel;
    
    RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Other.Controller);
    
    if(RPRI != None && RPRI.bDebugAmmoLog && item.IsA('WeaponPickup')) {
        Log("RPGAmmoDebug pickup:" @ item.InventoryType @ "stored" @ WeaponPickup(item).AmmoAmount[0] @ WeaponPickup(item).AmmoAmount[1]);
        for(Inv = Other.Inventory; Inv != None; Inv = Inv.Inventory) {
            W = Weapon(Inv);
            if(W != None)
                Log("RPGAmmoDebug owned:" @ W @ W.AmmoAmount(0) @ W.AmmoAmount(1));
        }
    }

    //Block stock weapons that would corrupt SWX-style shared ammo (keeps the held weapon's ammo intact)
    if(item.IsA('WeaponPickup') && HasChildAmmoFor(Other, class<Weapon>(item.InventoryType))) {
        bAllowPickup = 0;
        return true;
    }

    //Modified weapon pickup
    if(item.IsA('WeaponPickup')) {
        WPM = class'RPGWeaponPickupModifier'.static.GetFor(WeaponPickup(item));
        if(WPM != None) {
            //Remove thrown weapon
            if(RPRI != None) {
                RPRI.RemoveThrownWeapon(class<Weapon>(item.InventoryType));
            }
        
            //Simulate using modifier
            class'RPGWeaponPickupModifier'.static.SimulateWeaponPickup(
                WeaponPickup(item),
                Other,
                WPM.ModifierClass,
                WPM.ModifierLevel,
                WPM.bIdentified,
                true);
            
            if(item == None || item.bDeleteMe || item.bPendingDelete) {
                WPM.Destroy();
            }
            
            bAllowPickup = 0;
            return true;
        } else if(RPGMut.CheckPDP(Other, class<Weapon>(item.InventoryType))) {
            //Simulate using random
            ModifierClass = None;
            ModifierLevel = -100;
            
            if(RPRI != None) {
                for (x = 0; x < RPRI.Abilities.length; x++) {
                    if(RPRI.Abilities[x].bAllowed) {
                        if(!RPRI.Abilities[x].ModifyGrantedWeapon(class<Weapon>(item.InventoryType), ModifierClass, ModifierLevel)) {
                            //don't allow pickup
                            bAllowPickup = 0;
                            return true;
                        }
                    }
                }
            }
            
            if(ModifierClass == None) {
                ModifierClass = RPGMut.GetRandomWeaponModifier(class<Weapon>(item.InventoryType), Other);
                ModifierLevel = -100;
            }
            
            class'RPGWeaponPickupModifier'.static.SimulateWeaponPickup(
                WeaponPickup(item), Other, ModifierClass, ModifierLevel, RPGMut.GameSettings.bNoUnidentified);

            bAllowPickup = 0;
            return true;
        } else {
            //do nothing / normal pickup
        }
    }
    
    //Weapon Locker
    if(item.IsA('WeaponLocker') && RPGMut.CheckPDP(Other, class<Weapon>(item.InventoryType))) {
        //Simulate
        ModifierClass = None;
        ModifierLevel = -100;
        
        if(RPRI != None) {
            for (x = 0; x < RPRI.Abilities.length; x++) {
                if(RPRI.Abilities[x].bAllowed) {
                    if(!RPRI.Abilities[x].ModifyGrantedWeapon(class<Weapon>(item.InventoryType), ModifierClass, ModifierLevel)) {
                        //don't allow pickup
                        bAllowPickup = 0;
                        return true;
                    }
                }
            }
        }
        
        if(ModifierClass == None) {
            ModifierClass = RPGMut.GetRandomWeaponModifier(class<Weapon>(item.InventoryType), Other);
            ModifierLevel = -100;
        }
        
        if(class'RPGWeaponPickupModifier'.static.SimulateWeaponLocker(
            WeaponLocker(item), Other, ModifierClass, ModifierLevel, RPGMut.GameSettings.bNoUnidentified))
        {
         
            bAllowPickup = 0;
            return true;
        }
    }

	//increase value of ammo pickups based on Max Ammo stat
    if (RPRI != None)
    {
        for (x = 0; x < RPRI.Abilities.length; x++)
        {
            if(RPRI.Abilities[x].bAllowed)
            {
                if(RPRI.Abilities[x].OverridePickupQuery(Other, item, bAllowPickup))
                    return true;
            }
        }
    }
    
    if(item.IsA('Ammo')) {
        //Handle ammo
        AmmoAmount = Ammo(item).AmmoAmount;
        AmmoClass = class<Ammunition>(item.InventoryType);
        
        //Find all weapons that can use this ammo type
        for(Inv = Other.Inventory; Inv != None; Inv = Inv.Inventory) {
            W = Weapon(Inv);
            if(W != None && (W.GetAmmoClass(0) == AmmoClass || W.GetAmmoClass(1) == AmmoClass)) {
                Weapons[Weapons.Length] = W;
            }
        }
        
        if(Weapons.Length > 0) {
            //Equal share for everyone!
            AmmoAmount /= Weapons.Length;
            
            //Give ammo
            for(x = 0; x < Weapons.Length; x++) {
                if(Weapons[x].GetAmmoClass(0) == AmmoClass) {
                    Weapons[x].AddAmmo(int(AmmoAmount), 0);
                } else if(Weapons[x].GetAmmoClass(1) == AmmoClass) {
                    Weapons[x].AddAmmo(int(AmmoAmount), 1);
                }
            }
            
            //Simulate stuff
            item.AnnouncePickup(Other);
            item.SetRespawn();
            
            bAllowPickup = 0;
            return true;
        } else {
            //no weapons for this type of ammo, proceed with usual scavenger pickup
        }
    }

	return Super.OverridePickupQuery(Other, item, bAllowPickup);
}

function ComboSuccess(Controller Who, class<Combo> ComboClass) {
    local RPGPlayerReplicationInfo RPRI;
    local int i;
    
    RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Who);
    if(RPRI != None) {
        for(i = 0; i < EXP_Combo.Length; i++) {
            if(string(ComboClass) ~= EXP_Combo[i].ComboClass) {
                RPRI.AwardExperience(EXP_Combo[i].Exp);
                break;
            }
        }
    }
}

function bool PreventDeath(Pawn Killed, Controller Killer, class<DamageType> damageType, vector HitLocation)
{
	local Inventory Inv;
	local Weapon W;
	local RPGWeaponModifier WM;
	local bool bAlreadyPrevented;
	local int x;
	local Controller KilledController;
	local Pawn KilledVehicleDriver;
	local RPGPlayerReplicationInfo KillerRPRI, KilledRPRI;
	local Ability_VehicleEject EjectorSeat;
	local Artifact_DoubleModifier DoubleMod;
	
	KillDamageType = damageType;
	
	if(bGameEnded)
		return Super.PreventDeath(Killed, Killer, damageType, HitLocation);
	
	//FIXME hotfix, must find a better solution
	DoubleMod = Artifact_DoubleModifier(Killed.FindInventoryType(class'Artifact_DoubleModifier'));
	if(DoubleMod != None && DoubleMod.bActive)
		DoubleMod.GotoState('');
	
	if((PlayerController(Killer) != None || Bot(Killer) != None) && damageType != None && Killer != Killed.Controller)
	{
		if(damageType == class'DamTypeTeleFrag' || damageType == class'DamTypeTeleFragged')
		{
			if(PlayerController(Killer) != None)
			{
				PlayerController(Killer).PlayAnnouncement(EagleEyeAnnouncement, 1, true);
				PlayerController(Killer).ReceiveLocalizedMessage(class'LocalMessage_EagleEye');
			}
			if(PlayerController(Killed.Controller) != None)
			{
				PlayerController(Killed.Controller).PlayAnnouncement(DisgraceAnnouncement, 1, true);
				PlayerController(Killed.Controller).ReceiveLocalizedMessage(class'LocalMessage_Disgrace');
			}
		}
	}

	bAlreadyPrevented = Super.PreventDeath(Killed, Killer, damageType, HitLocation);

	if (Killed.Controller != None)
		KilledController = Killed.Controller;
	else if (Killed.DrivenVehicle != None && Killed.DrivenVehicle.Controller != None)
		KilledController = Killed.DrivenVehicle.Controller;

	if (KilledController != None)
		KilledRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(KilledController);

	if(Vehicle(Killed) != None)
		KilledVehicleDriver = Vehicle(Killed).Driver;

	if (KilledRPRI != None)
	{
		//detect whether this player switched teams
		if(Level.Game.bTeamGame && KilledRPRI.PRI.Team.TeamIndex != KilledRPRI.Team)
		{
			KilledRPRI.bTeamChanged = true; //allow RPRI to react on spawn
			
			if(KilledVehicleDriver != None)
				Inv = KilledVehicleDriver.Inventory;
			else
				Inv = Killed.Inventory;
			
			while(Inv != None)
			{
				W = Weapon(Inv);
				if(W != None && class'Ability_Denial'.static.CanSaveWeapon(W))
				{
                    WM = class'RPGWeaponModifier'.static.GetFor(W);
					if(WM != None)
						KilledRPRI.QueueWeapon(W.class, WM.class, WM.Modifier);
					else
						KilledRPRI.QueueWeapon(W.class, None, 0);
				}

				Inv = Inv.Inventory;
			}
			
			return false; //cannot save from a team switch
		}
		else
		{
			//FIXME Pawn should probably still call PreventDeath() in cases like this, but it might be wiser to ignore the value
			if (!KilledController.bPendingDelete && (KilledController.PlayerReplicationInfo == None || !KilledController.PlayerReplicationInfo.bOnlySpectator))
			{
				for(x = 0; x < KilledRPRI.Abilities.length; x++)
				{
					if(KilledRPRI.Abilities[x].bAllowed)
					{
						if(KilledRPRI.Abilities[x].PreventDeath(Killed, Killer, damageType, HitLocation, bAlreadyPrevented))
							bAlreadyPrevented = true;
					}
				}
			}
		}
	}

	if(bAlreadyPrevented)
	{
		return true;
	}
	else //yes, ELSE. because vehicle ejection doesn't actually save the victim (the vehicle)
	{
		if(
			Killer != None &&
			Killer != KilledController &&
			KilledVehicleDriver != None)
		{
			KilledRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(KilledController);
			if (KilledRPRI == None)
			{
				Log("KilledRPRI not found for " $ Killed.GetHumanReadableName(), 'TitanRPG');
				return true;
			}
			
			EjectorSeat = Ability_VehicleEject(KilledRPRI.GetOwnedAbility(class'Ability_VehicleEject'));
			if(EjectorSeat != None && EjectorSeat.HasJustEjected())
			{
				//get data
				KillerRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killer);
				if (KillerRPRI == None)
				{
					Log("KillerRPRI not found for " $ Killer.GetHumanReadableName(), 'TitanRPG');
					return true;
				}

				ShareExperience(KillerRPRI,
					GetKillEXP(KillerRPRI, KilledRPRI, EXPMul_DestroyVehicle));

				KillerRPRI.PRI.Score += 1.f; //add a game point
				
				//reset killing spree for ejected player
				if(KilledVehicleDriver.GetSpree() > 4)
				{
					Killer.AwardAdrenaline(DeathMatch(Level.Game).ADR_MajorKill);
					ShareExperience(KillerRPRI, EXP_EndSpree);
					DeathMatch(Level.Game).EndSpree(Killer, KilledController);
				}
				
				if(KilledVehicleDriver.IsA('UnrealPawn'))
					UnrealPawn(KilledVehicleDriver).spree = 0;
			}
		}
	}
	
	if((damageType.default.bCausedByWorld || damageType == class'DamTypeTeleFrag') && Killed.Health > 0)
	{
		//if this damagetype is an instant kill that bypasses Pawn.TakeDamage() and calls Pawn.Died() directly
		//then we need to award EXP by damage for the rest of the monster's health
		//TODO: AwardEXPForDamage(Killer, class'RPGPlayerReplicationInfo'.static.GetFor(Killer), Killed, Killed.Health);
	}

	//Yet Another Invasion Hack - Invasion doesn't call ScoreKill() on the GameRules if a monster kills something
	//This one's so bad I swear I'm fixing it for a patch
	if(int(Level.EngineVersion) < 3190 && Level.Game.IsA('Invasion') && KilledController != None && MonsterController(Killer) != None)
	{
		if (KilledController.PlayerReplicationInfo != None)
			KilledController.PlayerReplicationInfo.bOutOfLives = true;

		ScoreKill(Killer, KilledController);
	}
	
	//unless another GameRules decides to prevent death, this is certain death
	if(KillerRPRI == None)
		KillerRPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killer);
	
	if(KillerRPRI != None)
		KillerRPRI.AdrenalineBeforeKill = Killer.Adrenaline;

	return false;
}

function bool PreventSever(Pawn Killed, name boneName, int Damage, class<DamageType> DamageType)
{
	local RPGPlayerReplicationInfo RPRI;
	local int x;

	if (Killed.Controller != None)
	{
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(Killed.Controller);
		if (RPRI != None)
		{
			for (x = 0; x < RPRI.Abilities.length; x++)
			{
				if(RPRI.Abilities[x].bAllowed)
				{
					if(RPRI.Abilities[x].PreventSever(Killed, boneName, Damage, DamageType))
						return true;
				}
			}
		}
	}

	return Super.PreventSever(Killed, boneName, Damage, DamageType);
}

function Timer()
{
	local RPGPlayerReplicationInfo RPRI;
	local Controller C;

	if(Level.Game.bGameEnded)
	{
		//Grant exp for win
		if(EXP_Win > 0)
		{
			if(TeamInfo(Level.Game.GameReplicationInfo.Winner) != None)
			{
				for (C = Level.ControllerList; C != None; C = C.NextController)
				{
					if (C.PlayerReplicationInfo != None && C.PlayerReplicationInfo.Team == Level.Game.GameReplicationInfo.Winner)
					{
						RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
						if (RPRI != None)
							RPRI.AwardExperience(EXP_Win);
					}
				}
			}
			else if (PlayerReplicationInfo(Level.Game.GameReplicationInfo.Winner) != None
				  && Controller(PlayerReplicationInfo(Level.Game.GameReplicationInfo.Winner).Owner) != None )
			{
				RPRI = class'RPGPlayerReplicationInfo'.static.GetForPRI(PlayerReplicationInfo(Level.Game.GameReplicationInfo.Winner));
				if (RPRI != None)
					RPRI.AwardExperience(EXP_Win);
			}
		}
		
		RPGMut.EndGame();
		SetTimer(0, false);
	}
}

function bool HandleRestartGame()
{
	return Super.HandleRestartGame();
}

static function RegisterWeaponKill(PlayerReplicationInfo Killer, PlayerReplicationInfo Victim, class<Weapon> WeaponClass)
{
	local int i;
	local bool bFound;
	local TeamPlayerReplicationInfo TPRI;
	local TeamPlayerReplicationInfo.WeaponStats NewWeaponStats;
	
	if(WeaponClass == None)
		return;

	//kill for the killer
	TPRI = TeamPlayerReplicationInfo(Killer);
	if(TPRI != None)
	{
		bFound = false;
		for (i = 0; i < TPRI.WeaponStatsArray.Length; i++ )
		{
			if(TPRI.WeaponStatsArray[i].WeaponClass == WeaponClass)
			{
				TPRI.WeaponStatsArray[i].Kills++;
				bFound = true;
				break;
			}
		}

		if(!bFound)
		{
			NewWeaponStats.WeaponClass = WeaponClass;
			NewWeaponStats.Kills = 1;
			NewWeaponStats.Deaths = 0;
			NewWeaponStats.DeathsHolding = 0;
			TPRI.WeaponStatsArray[TPRI.WeaponStatsArray.Length] = NewWeaponStats;
		}
	}
	
	//death for the victim
	TPRI = TeamPlayerReplicationInfo(Victim);
	if(TPRI != None)
	{
		bFound = false;
		for (i = 0; i < TPRI.WeaponStatsArray.Length; i++ )
		{
			if(TPRI.WeaponStatsArray[i].WeaponClass == WeaponClass)
			{
				TPRI.WeaponStatsArray[i].Deaths++;
				bFound = true;
				break;
			}
		}

		if(!bFound)
		{
			NewWeaponStats.WeaponClass = WeaponClass;
			NewWeaponStats.Kills = 0;
			NewWeaponStats.Deaths = 1;
			NewWeaponStats.DeathsHolding = 0;
			TPRI.WeaponStatsArray[TPRI.WeaponStatsArray.Length] = NewWeaponStats;
		}
	}
}

defaultproperties
{
	bDamageLog=False
	bShowDamageNumbers=True

	DisgraceAnnouncement=Sound'TitanRPG_DorianV1.TranslocSounds.Disgrace'
	EagleEyeAnnouncement=Sound'TitanRPG_DorianV1.TranslocSounds.EagleEye'
	DirectDamageTypes(0)=class'DamTypeEmo'
	DirectDamageTypes(1)=class'DamTypePoison'
	DirectDamageTypes(2)=class'DamTypeRetaliation'
	DirectDamageTypes(3)=class'DamTypeFatality'
	NoUDamageTypes(0)=class'DamTypeRetaliation'
	
	//Kills
	EXP_Frag=1.00
	EXP_SelfFrag=0.00 //-1.00 really, but we don't want to lose exp here
	EXP_TeamFrag=0.00
	EXP_TypeKill=0.00
	
	EXP_EndSpree=5.00
	EXP_CriticalFrag=3.00
	
	EXP_FirstBlood=5.00
	EXP_KillingSpree(0)=5.00
	EXP_KillingSpree(1)=5.00
	EXP_KillingSpree(2)=5.00
	EXP_KillingSpree(3)=5.00
	EXP_KillingSpree(4)=5.00
	EXP_KillingSpree(5)=5.00
	EXP_MultiKill(0)=5.00
	EXP_MultiKill(1)=5.00
	EXP_MultiKill(2)=5.00
	EXP_MultiKill(3)=5.00
	EXP_MultiKill(4)=5.00
	EXP_MultiKill(5)=5.00
	EXP_MultiKill(6)=5.00
	
	//Special kills
	EXP_Telefrag=1.00
	EXP_Headshot=1.00
    
    //Awards
	EXP_HeadHunter=15.00
	EXP_ComboWhore=15.00
	EXP_FlakMonkey=15.00
    EXP_RoadRampage=15.00
    EXP_Daredevil=0.01 //per daredevil point

	//Game events
	EXP_Win=30
	
    EXP_DestroyPowercore=50
    EXP_DestroyPowernode=5
    EXP_DestroyConstructingPowernode=2.50
    EXP_ConstructPowernode=2.50
    EXP_HealPowernode=0.01

	EXP_ReturnFriendlyFlag=3.00
	EXP_ReturnEnemyFlag=5.00
	EXP_FlagDenial=7.00

	EXP_FlagCapFirstTouch=5.00
	EXP_FlagCapAssist=5.00
	EXP_FlagCapFinal=5.00
	
	EXP_ObjectiveCompleted=1.00
	
	EXP_BallThrownFinal=5.00
	EXP_BallCapFinal=10.00
	EXP_BallScoreAssist=5.00
	
	EXP_DOMScore=5.00
	
	//TitanRPG
	EXP_Healing=0.01
	EXP_TeamBooster=0.10 //per second per healed player (excluding yourself)
	
	//Misc
	EXP_VehicleRepair=0.005 //experience for repairing one "health point"
	EXP_Assist=15.00 //Score Assist
    
	//Multipliers
	EXPMul_DestroyVehicle=0.67
	EXPMul_SummonKill=0.67
}
