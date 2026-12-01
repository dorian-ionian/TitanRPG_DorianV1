//=============================================================================
// RPGMeshCloner.
// Copies StaticMeshes from the map. Primary fire grabs the mesh under the
// crosshair and shows a preview there. The next primary press places a clone
// and returns to grab mode. Alt fire cycles the preview through rotate and
// resize modes, driven by mouse movement.
//=============================================================================
class RPGMeshCloner extends ShockRifle;

var int MaxClones;				// set by Ability_MeshCloner from its level
var int AdjustMode;				// 0 = follow crosshair, 1 = rotate, 2 = resize
var float MaxReach;
var float RotateSensitivity;	// rotator units per mouse unit
var float ResizeSensitivity;	// fraction of scale per mouse unit
var float MinScale;
var float MaxScale;

var StaticMesh ClonedMesh;		// server copy of the last mesh the beam hit
var StaticMesh PreviewMesh;		// client copy of the same mesh
var RPGMeshClone Preview;		// client-only preview actor
var float PreviewScale;

replication
{
	reliable if (Role < ROLE_Authority)
		ServerStoreMesh, ServerPlaceClone;
}

simulated function bool HasAmmo()
{
	return true;
}

// Fire is handled here, so the stock ShockRifle fire modes never run. Returning false
// stops Weapon.ClientStartFire from calling ServerStartFire.
simulated function bool StartFire(int Mode)
{
	local vector HitLoc, HitNorm;
	local Actor HitActor;

	if (Mode == 1)
	{
		if (Preview != None)
			AdjustMode = (AdjustMode + 1) % 3;
		return false;
	}

	if (Preview != None)
	{
		PlacePreview();
		return false;
	}

	HitActor = TraceCrosshair(HitLoc, HitNorm);
	if (HitActor != None && HitActor.DrawType == DT_StaticMesh && HitActor.StaticMesh != None)
	{
		PreviewMesh = HitActor.StaticMesh;
		ServerStoreMesh(HitActor);
	}

	if (PreviewMesh != None)
		SpawnPreview(HitLoc);

	return false;
}

simulated function Actor TraceCrosshair(out vector HitLoc, out vector HitNorm)
{
	local vector Start, End, X;
	local Actor A;

	X = vector(Instigator.Controller.Rotation);
	Start = Instigator.Location + Instigator.EyePosition();
	End = Start + X * MaxReach;

	A = Trace(HitLoc, HitNorm, End, Start, true);
	if (A == None)
		HitLoc = End;

	return A;
}

simulated function SpawnPreview(vector Loc)
{
	local rotator SpawnRot;

	SpawnRot.Yaw = Instigator.Rotation.Yaw;
	Preview = Spawn(class'RPGMeshClone',,, Loc, SpawnRot);
	if (Preview == None)
		return;

	PreviewScale = 1.0;
	Preview.Configure(PreviewMesh, PreviewScale);
	Preview.SetCollision(false, false, false);
	AdjustMode = 0;
}

simulated function ClearPreview()
{
	if (Preview != None)
		Preview.Destroy();

	Preview = None;
	AdjustMode = 0;
}

simulated function PlacePreview()
{
	local vector Loc;
	local rotator Rot;
	local float Scl;

	Loc = Preview.Location;
	Rot = Preview.Rotation;
	Scl = PreviewScale;

	ClearPreview();
	ServerPlaceClone(Loc, Rot, Scl);
}

// Follows the crosshair in place mode. In rotate and resize modes, the mouse
// drives the preview. The mouse is cleared so the camera doesn't turn with it.
simulated event WeaponTick(float dt)
{
	local PlayerController PC;
	local vector HitLoc, HitNorm;
	local rotator R;

	Super.WeaponTick(dt);

	if (Preview == None || Instigator == None || Instigator.Controller == None)
		return;

	PC = PlayerController(Instigator.Controller);
	if (PC == None)
		return;

	if (AdjustMode == 0)
	{
		TraceCrosshair(HitLoc, HitNorm);
		Preview.SetLocation(HitLoc);
		return;
	}

	if (AdjustMode == 1)
	{
		R = Preview.Rotation;
		R.Yaw += int(PC.aMouseX * RotateSensitivity);
		R.Pitch -= int(PC.aMouseY * RotateSensitivity);
		Preview.SetRotation(R);
	}
	else
	{
		PreviewScale = FClamp(PreviewScale * (1.0 + PC.aMouseY * ResizeSensitivity), MinScale, MaxScale);
		Preview.SetDrawScale(PreviewScale);
	}

	PC.aMouseX = 0;
	PC.aMouseY = 0;
}

simulated function bool PutDown()
{
	ClearPreview();
	return Super.PutDown();
}

simulated function Destroyed()
{
	ClearPreview();
	Super.Destroyed();
}

function ServerStoreMesh(Actor A)
{
	if (A == None || A.DrawType != DT_StaticMesh || A.StaticMesh == None || Instigator == None)
		return;

	if (VSize(A.Location - Instigator.Location) > MaxReach + 500)
		return;

	ClonedMesh = A.StaticMesh;
}

function ServerPlaceClone(vector Loc, rotator Rot, float Scl)
{
	local RPGMeshClone C;

	if (ClonedMesh == None || Instigator == None || Instigator.Controller == None)
		return;

	if (VSize(Loc - Instigator.Location) > MaxReach + 500)
		return;

	if (CountClones() >= MaxClones)
	{
		if (PlayerController(Instigator.Controller) != None)
			PlayerController(Instigator.Controller).ClientMessage("Mesh clone limit reached ("$MaxClones$")");
		return;
	}

	C = Spawn(class'RPGMeshClone', Instigator.Controller,, Loc, Rot);
	if (C == None)
		return;

	C.Configure(ClonedMesh, FClamp(Scl, MinScale, MaxScale));
	C.StartMonsterScan();
}

function int CountClones()
{
	local RPGMeshClone C;
	local int N;

	foreach DynamicActors(class'RPGMeshClone', C)
	{
		if (C.Owner == Instigator.Controller)
			N++;
	}
	return N;
}

defaultproperties
{
	ItemName="Mesh Cloner/Placer"
	PickupClass=None
	MaxClones=1
	MaxReach=6000.000000
	RotateSensitivity=91.000000
	ResizeSensitivity=0.002000
	MinScale=0.100000
	MaxScale=10.000000
	PreviewScale=1.000000
}
