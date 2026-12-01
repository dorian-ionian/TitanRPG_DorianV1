class Ability_MeshCloner extends RPGAbility;

// Gives the Mesh Cloner/Placer alongside the stock Shock Rifle. Each level allows one more live clone.
function ModifyPawn(Pawn Other) {
	local RPGMeshCloner Cloner;

	Super.ModifyPawn(Other);

	Cloner = RPGMeshCloner(Other.FindInventoryType(class'RPGMeshCloner'));
	if(Cloner != None) {
		Cloner.MaxClones = AbilityLevel;
		return;
	}

	Cloner = Other.Spawn(class'RPGMeshCloner', Other);
	if(Cloner != None) {
		Cloner.MaxClones = AbilityLevel;
		Cloner.GiveTo(Other);
	}
}

defaultproperties {
	AbilityName="Mesh Cloner/Placer"
	Description="Adds the Mesh Cloner/Placer weapon. Primary fire on a static mesh copies it and shows a preview at your crosshair. Fire again to place the clone. Alt fire cycles the preview between rotate and resize modes, controlled by mouse movement. Each level allows one more live clone."
	StartingCost=5
	CostAddPerLevel=0
	MaxLevel=2
	Category=class'AbilityCategory_Engineer'
}
