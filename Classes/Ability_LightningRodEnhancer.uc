class Ability_LightningRodEnhancer extends RPGAbility;

// Returns the multiplier applied to the Lightning Rod's strike frequency for this controller.
static function float GetRateScale(Controller C)
{
	local RPGPlayerReplicationInfo RPRI;
	local int Level;

	if (C == None)
		return 1.0;

	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(C);
	if (RPRI == None)
		return 1.0;

	Level = RPRI.HasAbility(class'Ability_LightningRodEnhancer');
	return 1.0 + float(Level) * class'Ability_LightningRodEnhancer'.default.BonusPerLevel;
}

simulated function string DescriptionText()
{
	return repl(Super.DescriptionText(), "$1", class'Util'.static.FormatPercent(BonusPerLevel));
}

defaultproperties {
	AbilityName="Lightning Rod Enhancer"
	Description="Increases the strike frequency of the Lightning Rod by $1 per level."
	StartingCost=5
	CostAddPerLevel=0
	MaxLevel=2
	BonusPerLevel=0.5
	Category=class'AbilityCategory_Artifacts'
}
