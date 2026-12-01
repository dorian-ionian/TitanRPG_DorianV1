//=============================================================================
// RPGMeshClone.
// A StaticMesh copy placed by RPGMeshCloner. It is unlit, solid, and takes
// damage from anything until its health runs out. The same class is used for
// the client-side preview, which is spawned without collision.
//=============================================================================
class RPGMeshClone extends Decoration;

var() float HealthPerRadius;	// health per unit of mesh bounding-sphere radius
var() int MinHealth;
var() int MaxHealth;
var() float MonsterAggroRadius;	// monsters within this range are redirected to attack the clone
var() float WallMinAttackRange;	// ranged monsters closer than this won't be redirected to shoot it
var() float BotScanInterval;	// how often (seconds) to look for monsters to target the clone

// Sets the mesh, scale, collision and health from the mesh's size. Health follows the
// bounding-sphere radius, which is the complexity proxy for the mesh.
function Configure(StaticMesh M, float Scl)
{
	local float Radius;

	SetStaticMesh(M);
	SetDrawScale(Scl);

	Radius = GetRenderBoundingSphere().W;
	if (Radius <= 0)
		Radius = 64;	// unverified: bounds may be unavailable for an unrendered mesh
	Health = int(FClamp(Radius * HealthPerRadius, MinHealth, MaxHealth));
	SetCollisionSize(Radius * 0.7, Radius * 0.5);
	SetCollision(true, true, true);
}

// Decoration.TakeDamage pushes the actor into physics on a non-lethal hit. Clones stay put.
function TakeDamage(int NDamage, Pawn InstigatedBy, vector HitLocation, vector Momentum, class<DamageType> DamageType)
{
	if (Health <= 0)
		return;

	Health -= NDamage;
	if (Health <= 0)
		Destroy();
}

// Called by the cloner once the server has placed the clone. The preview never calls it, so a
// listen server's local preview doesn't attract monsters.
function StartMonsterScan()
{
	SetTimer(BotScanInterval, false);
}

event Timer()
{
	if (Health <= 0)
		return;

	AttractNearbyMonsters();
	SetTimer(BotScanInterval, false);
}

// Redirects monsters to shoot the clone only when it sits on their path, the same way walls are targeted.
function AttractNearbyMonsters()
{
	local Controller C;
	local float Dist;
	local vector ToTarget;

	for (C = Level.ControllerList; C != None; C = C.NextController)
	{
		if (C.Pawn == None || MonsterController(C) == None || FriendlyMonsterController(C) != None)
			continue;

		Dist = VSize(C.Pawn.Location - Location);
		if (Dist > MonsterAggroRadius)
			continue;

		if (C.Pawn.Weapon != None && Dist < WallMinAttackRange)
			continue;

		if (C.Pawn.IsFiring() || !BlocksMonsterPath(C))
			continue;

		if (C.Pawn.Weapon != None && !C.Pawn.CanAttack(self))
			continue;

		Dist = VSize(Location - C.Pawn.Location);
		if (C.Pawn.Weapon == None && Dist > C.Pawn.MeleeRange + C.Pawn.CollisionRadius + CollisionRadius)
		{
			C.MoveTarget = self;
			if (C.Pawn.Physics == PHYS_Flying)
			{
				C.Pawn.Velocity = Normal(Location - C.Pawn.Location) * C.Pawn.AirSpeed;
			}
			else
			{
				ToTarget = Location - C.Pawn.Location;
				ToTarget.Z = 0;
				C.Pawn.Velocity = Normal(ToTarget) * C.Pawn.GroundSpeed;
			}
		}

		C.Focus = self;
		C.FireWeaponAt(self);
	}
}

// True if the clone is the first thing a monster's enemy, move target or route goal runs into.
function bool BlocksMonsterPath(Controller C)
{
	local vector HitLocation, HitNormal;

	if (C.Enemy != None && C.Pawn.Trace(HitLocation, HitNormal, C.Enemy.Location, C.Pawn.Location, true) == self)
		return true;

	if (C.MoveTarget != None && C.Pawn.Trace(HitLocation, HitNormal, C.MoveTarget.Location, C.Pawn.Location, true) == self)
		return true;

	if (C.RouteGoal != None && C.Pawn.Trace(HitLocation, HitNormal, C.RouteGoal.Location, C.Pawn.Location, true) == self)
		return true;

	return false;
}

defaultproperties
{
	MonsterAggroRadius=3000.000000
	WallMinAttackRange=100.000000
	BotScanInterval=0.750000
	DrawType=DT_StaticMesh
	bStatic=False
	bStasis=False
	bUnlit=True
	bBlockActors=True
	bBlockPlayers=True
	bProjTarget=True
	HealthPerRadius=2.000000
	MinHealth=100
	MaxHealth=5000
}
