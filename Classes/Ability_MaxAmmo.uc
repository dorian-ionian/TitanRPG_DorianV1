class Ability_MaxAmmo extends RPGAbility;

//Max Ammo is applied per owner by RPGPlayerReplicationInfo.SweepOwnedAmmo,
//which sets the MaxAmmo of this owner's Ammunition instances. Class defaults
//are never written, so one player's bonus cannot leak into other players.

simulated function string DescriptionText() {
    return repl(Super.DescriptionText(), "$1", class'Util'.static.FormatPercent(BonusPerLevel));
}

defaultproperties {
    AbilityName="Max Ammo"
    StatName="Max Ammo Bonus"
    Description="Increases each weapon's maximum ammo by $1 per level."
    MaxLevel=20
    StartingCost=5
    BonusPerLevel=0.05
    Category=class'AbilityCategory_Weapons'
}
