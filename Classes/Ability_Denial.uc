class Ability_Denial extends RPGAbility;

var config array<class<Weapon> > ForbiddenWeaponTypes;

struct StoredWeapon
{
	var class<Weapon> WeaponClass;
	var class<RPGWeaponModifier> ModifierClass;
	var int Modifier;
	var int Ammo[2];
	var int Kills; //kills with this weapon during the life it was saved from
};
var array<StoredWeapon> StoredWeapons;

simulated function int Cost()
{
    return Super.Cost();
}

static function bool CanSaveWeapon(Weapon W)
{
	local int x;

	if(W == None)
		return false;
		
	for(x = 0; x < default.ForbiddenWeaponTypes.Length; x++)
	{
		if(ClassIsChildof(W.class, default.ForbiddenWeaponTypes[x]))
			return false;
	}

	return true;
}

function bool PreventDeath(Pawn Killed, Controller Killer, class<DamageType> DamageType, vector HitLocation, bool bAlreadyPrevented)
{
	local Inventory Inv;
	local Ability_VehicleEject EjectorSeat;

	// Ejector Seat hack.
	if(Vehicle(Killed) != None && Killed.Controller != None)
	{
		EjectorSeat = Ability_VehicleEject(RPRI.GetOwnedAbility(class'Ability_VehicleEject'));
		if(EjectorSeat != None && EjectorSeat.CanEjectDriver(Vehicle(Killed)))
			return false;
	}

	//dying in a vehicle saves the driver's weapons
	if(Killed.IsA('Vehicle'))
	{
		if(Vehicle(Killed).Driver == None)
			return false;
		Killed = Vehicle(Killed).Driver;
	}

	for(Inv = Killed.Inventory; Inv != None; Inv = Inv.Inventory)
	{
		if(Weapon(Inv) != None)
			TryStoreWeapon(Weapon(Inv));
	}
	
	//Make current weapon unthrowable so it doesn't get dropped
	if(Killed.Weapon != None)
		Killed.Weapon.bCanThrow = false;
	
	return false;
}

function TryStoreWeapon(Weapon W)
{
	local RPGWeaponModifier WM;
	local StoredWeapon SW;
	
	if(W == None || !CanSaveWeapon(W))
		return;
	
    SW.WeaponClass = W.class;
    SW.Kills = RPRI.GetSpawnKills(W.class);

    SW.Ammo[0] = W.AmmoAmount(0);
    SW.Ammo[1] = W.AmmoAmount(1);
    
	WM = class'RPGWeaponModifier'.static.GetFor(W);
	if(WM != None) {
        SW.ModifierClass = WM.class;
        SW.Modifier = WM.Modifier;
	} else {
		SW.ModifierClass = None;
		SW.Modifier = 0;
	}
	
	StoredWeapons[StoredWeapons.Length] = SW;
}

function ModifyPawn(Pawn Other)
{
	local int i;

	Super.ModifyPawn(Other);

	//saved weapons replace configability grants and are capped by WeaponGrantLimit in RPRI
	for(i = 0; i < StoredWeapons.Length; i++)
	{
		RPRI.QueueWeapon(
			StoredWeapons[i].WeaponClass,
			StoredWeapons[i].ModifierClass,
			StoredWeapons[i].Modifier,
			StoredWeapons[i].Ammo[0],
			StoredWeapons[i].Ammo[1],
			false,
			true,
			StoredWeapons[i].Kills
		);
	}

	StoredWeapons.Length = 0;
}

simulated function string DescriptionText()
{
	local string Limit;

	Limit = "All";
	if(RPRI != None && RPRI.WeaponGrantLimitInfo > 0)
		Limit = string(RPRI.WeaponGrantLimitInfo);

	return ReplaceLimitToken(Super.DescriptionText(), Limit);
}

simulated function string ReplaceLimitToken(string Text, string Value)
{
	local string Token;
	local int p;

	Token = "[WeaponGrantLimit]";
	p = InStr(Text, Token);
	while(p >= 0)
	{
		Text = Left(Text, p) $ Value $ Mid(Text, p + Len(Token));
		p = InStr(Text, Token);
	}
	return Text;
}

defaultproperties
{
	AbilityName="Denial"
	LevelDescription(0)="Up to [WeaponGrantLimit] of your weapons and their ammo are saved when you die and you respawn with them, prioritising the ones you got the most kills with this life. Your starting Assault Rifle and Shield Gun don't count toward the limit. Super weapons and the Ball Launcher are not saved. Dying in a vehicle saves the driver's weapons."
	MaxLevel=1
	bUseLevelCost=true
	LevelCost(0)=20
	ForbiddenWeaponTypes(0)=class'XWeapons.BallLauncher'
	ForbiddenWeaponTypes(1)=class'XWeapons.Redeemer'
	ForbiddenWeaponTypes(2)=class'XWeapons.Painter'
	ForbiddenWeaponTypes(3)=class'XWeapons.TransLauncher'
	ForbiddenWeaponTypes(4)=class'UT2k4AssaultFull.Weapon_SpaceFighter'
	ForbiddenWeaponTypes(5)=class'UT2k4AssaultFull.Weapon_SpaceFighter_Skaarj'
	ForbiddenWeaponTypes(6)=class'UT2k4Assault.Weapon_Turret_Minigun' //however this should happen...
	Category=class'AbilityCategory_Weapons'
}

