class Ability_MaxAmmo extends RPGAbility;

//Max Ammo only changes the MaxAmmo of THIS owner's Ammunition instances
//(same approach as RPGStatsInv). Class defaults are never written, so one
//player's bonus cannot leak into other players' ammo.

//how often the owner's ammo caps are re-applied (new ammo instances start
//at the stock cap, and the HUD needs the instance value on the client too)
var float SweepInterval;

simulated event PostBeginPlay()
{
    Super.PostBeginPlay();
    SetTimer(SweepInterval, true);
}

simulated function Timer()
{
    if(Instigator != None)
        ApplyOwnerAmmoMax(Instigator);
}

//Raised FragOps capacity for a weapon class WITHOUT mutating the class
//default - Ability_AmmoRegen uses this so the regen cap is the MaxAmmo
//bonus even before the sweep/held-weapon path raised the class default.
function int GetRaisedAmmoCharge(class<Weapon> WeaponClass, int Mode)
{
    local int BaseCharge;

    if(WeaponClass == None || Mode < 0 || Mode > 1)
        return 0;

    BaseCharge = GetBaseAmmoCharge(WeaponClass, Mode);
    if(BaseCharge <= 0)
        return 0;

    return Max(WeaponClass.default.AmmoCharge[Mode], int(float(BaseCharge) * (1.0 + AbilityLevel * BonusPerLevel)));
}

function RPGRules GetRPGRules() {
    return class'RPGRules'.static.Instance(Level);
}

//stock cap: class defaults are never raised by this ability, so the class
//default is the unmodified value on server and client alike
function int GetBaseAmmoMax(class<Ammunition> AmmoClass) {
    if(AmmoClass == None)
        return 0;

    return AmmoClass.Default.MaxAmmo;
}

function int GetBaseAmmoCharge(class<Weapon> WeaponClass, int Mode) {
    local RPGRules Rules;

    if(WeaponClass == None || Mode < 0 || Mode > 1)
        return 0;

    if(WeaponClass.default.AmmoCharge[Mode] <= 0)
        return 0; //this fire mode has no ammo

    Rules = GetRPGRules();
    if(Rules == None)
        return WeaponClass.default.AmmoCharge[Mode];

    return Rules.GetOriginalAmmoCharge(WeaponClass, Mode);
}

function SetWeaponChargeMax(class<Weapon> WeaponClass, int Mode, int NewMax) {
    if(WeaponClass != None && Mode >= 0 && Mode <= 1
        && WeaponClass.default.AmmoCharge[Mode] > 0
        && NewMax > WeaponClass.default.AmmoCharge[Mode]) {
        WeaponClass.default.AmmoCharge[Mode] = NewMax;
    }
}

function ApplyOwnerAmmoMax(Pawn P)
{
    local Inventory Inv;
    local Ammunition AmmoInst;
    local int MaxAmmo;
    local float Factor;

    if(P == None)
        return;

    Factor = 1.0 + AbilityLevel * BonusPerLevel;

    for(Inv = P.Inventory; Inv != None; Inv = Inv.Inventory) {
        AmmoInst = Ammunition(Inv);
        if(AmmoInst == None)
            continue;

        MaxAmmo = int(float(GetBaseAmmoMax(AmmoInst.class)) * Factor);
        if(AmmoInst.MaxAmmo != MaxAmmo)
            AmmoInst.MaxAmmo = MaxAmmo;

        if(Role == ROLE_Authority && AmmoInst.AmmoAmount > MaxAmmo)
            AmmoInst.AmmoAmount = MaxAmmo;
    }
}

function ModifyPawn(Pawn Other) {
    Super.ModifyPawn(Other);

    if(Role == ROLE_Authority)
        ApplyOwnerAmmoMax(Other);
}

simulated function string DescriptionText() {
    return repl(Super.DescriptionText(), "$1", class'Util'.static.FormatPercent(BonusPerLevel));
}

defaultproperties {
    SweepInterval=2.000000
    AbilityName="Max Ammo"
    StatName="Max Ammo Bonus"
    Description="Increases each weapon's maximum ammo by $1 per level."
    MaxLevel=20
    StartingCost=5
    BonusPerLevel=0.05
    Category=class'AbilityCategory_Weapons'
}
