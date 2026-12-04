class Ability_LightningRodEfficiency extends RPGAbility;

// Returns the multiplier applied to the Lightning Rod's adrenaline drain for this controller.
static function float GetCostScale(Controller C)
{
	local RPGPlayerReplicationInfo RPRI;
	local int Level;

	if (C == None)
		return 1.0;

	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
	if (RPRI == None)
		return 1.0;

	Level = RPRI.HasAbility(class'Ability_LightningRodEfficiency');
	return FMax(0.0, 1.0 - float(Level) * class'Ability_LightningRodEfficiency'.default.BonusPerLevel);
}

simulated function string DescriptionText()
{
	return repl(Super.DescriptionText(), "$1", class'Util'.static.FormatPercent(BonusPerLevel));
}

defaultproperties {
	AbilityName="Lightning Rod Efficiency"
	Description="Reduces the adrenaline cost of the Lightning Rod by $1 per level."
	StartingCost=5
	CostAddPerLevel=0
	MaxLevel=5
	BonusPerLevel=0.1
	Category=class'AbilityCategory_Artifacts'
}
