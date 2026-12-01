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

defaultproperties
{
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
