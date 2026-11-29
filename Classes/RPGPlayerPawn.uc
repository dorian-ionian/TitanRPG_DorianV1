class RPGPlayerPawn extends InvasionProv1_7.InvasionProxPawn;

// Stock Pawn.NextWeapon/PrevWeapon recurse once per inventory item, so a
// long chain (TitanRPG grants) hits the engine's 250-call limit and the
// wheel selects nothing. These loop over the chain instead, applying the
// same selection rules as Weapon.NextWeapon/PrevWeapon.
simulated function Weapon RPGPickWeapon(Weapon W, Weapon CurrentChoice, Weapon CurrentWeapon, bool bNext)
{
	if (CurrentChoice == None)
	{
		if (CurrentWeapon != W)
			return W;
		return CurrentChoice;
	}

	if (bNext)
	{
		if (W.InventoryGroup == CurrentWeapon.InventoryGroup)
		{
			if ( (W.GroupOffset > CurrentWeapon.GroupOffset)
				&& ((CurrentChoice.InventoryGroup != W.InventoryGroup) || (W.GroupOffset < CurrentChoice.GroupOffset)) )
				return W;
		}
		else if (W.InventoryGroup == CurrentChoice.InventoryGroup)
		{
			if (W.GroupOffset < CurrentChoice.GroupOffset)
				return W;
		}
		else if (W.InventoryGroup < CurrentChoice.InventoryGroup)
		{
			if ( (W.InventoryGroup > CurrentWeapon.InventoryGroup) || (CurrentChoice.InventoryGroup < CurrentWeapon.InventoryGroup) )
				return W;
		}
		else if ( (CurrentChoice.InventoryGroup < CurrentWeapon.InventoryGroup) && (W.InventoryGroup > CurrentWeapon.InventoryGroup) )
			return W;
	}
	else
	{
		if (W.InventoryGroup == CurrentWeapon.InventoryGroup)
		{
			if ( (W.GroupOffset < CurrentWeapon.GroupOffset)
				&& ((CurrentChoice.InventoryGroup != W.InventoryGroup) || (W.GroupOffset > CurrentChoice.GroupOffset)) )
				return W;
		}
		else if (W.InventoryGroup == CurrentChoice.InventoryGroup)
		{
			if (W.GroupOffset > CurrentChoice.GroupOffset)
				return W;
		}
		else if (W.InventoryGroup > CurrentChoice.InventoryGroup)
		{
			if ( (W.InventoryGroup < CurrentWeapon.InventoryGroup) || (CurrentChoice.InventoryGroup > CurrentWeapon.InventoryGroup) )
				return W;
		}
		else if ( (CurrentChoice.InventoryGroup > CurrentWeapon.InventoryGroup) && (W.InventoryGroup < CurrentWeapon.InventoryGroup) )
			return W;
	}

	return CurrentChoice;
}

simulated function Weapon RPGCycleWeapon(bool bNext, Weapon CurrentWeapon)
{
	local Inventory I;
	local Weapon Choice;

	for (I = Inventory; I != None; I = I.Inventory)
	{
		if (Weapon(I) != None && Weapon(I).HasAmmo())
			Choice = RPGPickWeapon(Weapon(I), Choice, CurrentWeapon, bNext);
	}

	return Choice;
}

// Stock Powerups.SelectNext also recurses once per inventory item, so the
// artifact cycle stalls on long chains. This walks AllInventory instead.
exec function NextItem()
{
	local Powerups Inv, First;
	local bool bPassed;

	if (Inventory == None)
		return;

	bPassed = (SelectedItem == None);
	foreach AllInventory(class'Powerups', Inv)
	{
		if (!Inv.bActivatable)
			continue;
		if (First == None)
			First = Inv;
		if (bPassed)
		{
			SelectedItem = Inv;
			return;
		}
		if (Inv == SelectedItem)
			bPassed = true;
	}
	SelectedItem = First;
}

simulated function PrevWeapon()
{
	if (Level.Pauser != None)
		return;

	if (Weapon == None && Controller != None)
	{
		Controller.SwitchToBestWeapon();
		return;
	}
	if (PendingWeapon != None)
	{
		if (PendingWeapon.bForceSwitch)
			return;
		PendingWeapon = RPGCycleWeapon(false, PendingWeapon);
	}
	else
		PendingWeapon = RPGCycleWeapon(false, Weapon);

	if (PendingWeapon != None)
		Weapon.PutDown();
}

simulated function NextWeapon()
{
	if (Level.Pauser != None)
		return;

	if (Weapon == None && Controller != None)
	{
		Controller.SwitchToBestWeapon();
		return;
	}
	if (PendingWeapon != None)
	{
		if (PendingWeapon.bForceSwitch)
			return;
		PendingWeapon = RPGCycleWeapon(true, PendingWeapon);
	}
	else
		PendingWeapon = RPGCycleWeapon(true, Weapon);

	if (PendingWeapon != None)
		Weapon.PutDown();
}

defaultproperties
{
}
