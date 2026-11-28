class Ability_AmmoRegen extends RPGAbility;

var config float RegenInterval;
var config int MinRegenPerLevel;

var MutTitanRPG RPGMut; //to avoid the nasty accessed none's at the end of a match

replication
{
	reliable if(Role == ROLE_Authority)
		RegenInterval, MinRegenPerLevel;
}

simulated event PostBeginPlay()
{
	Super.PostBeginPlay();
	
	RPGMut = class'MutTitanRPG'.static.Instance(Level);
}

function ModifyPawn(Pawn Other)
{
	Super.ModifyPawn(Other);
	SetTimer(RegenInterval, true);
}

//per owner: uses the instance's MaxAmmo, which the RPRI sweep raises for Max Ammo owners
function int GetRegenAmountFor(Ammunition Ammo)
{
	if(Ammo == None)
		return 0;

	return Max(MinRegenPerLevel * AbilityLevel, int(
		BonusPerLevel * float(AbilityLevel) * float(Ammo.MaxAmmo)));
}

function Timer()
{
	local Inventory Inv;
	local Ammunition Ammo;

	if(Instigator == None || Instigator.Health <= 0)
	{
		SetTimer(0.0f, false);
		return;
	}

	for(Inv = Instigator.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		Ammo = Ammunition(Inv);
		if(Ammo != None && !RPGMut.IsSuperWeaponAmmo(Ammo.Class))
			Ammo.AddAmmo(GetRegenAmountFor(Ammo));
	}
}

simulated function string DescriptionText()
{
	return Repl(
				Repl(
					Repl(Super.DescriptionText(), "$1", class'Util'.static.FormatPercent(BonusPerLevel)),
					"$2", MinRegenPerLevel),
				"$3", class'Util'.static.FormatFloat(RegenInterval));
}

defaultproperties
{
	BonusPerLevel=0.010000
	RegenInterval=3.000000
	MinRegenPerLevel=1
	
	AbilityName="Resupply"
	Description="Adds $1 of the max ammo (or at least $2) per level to each ammo type you own every $3 seconds.|Does not give ammo to superweapons or the translocator."
	StartingCost=5
	CostAddPerLevel=5
	MaxLevel=7
	Category=class'AbilityCategory_Weapons'
}
