//Rains ExperiencePickups across the whole map during the first wave of InvasionPro.
//Spawned by MutTitanRPG on the server only.
class RPGExperienceRain extends Info config(TitanRPG);

var config bool bFirstWaveXPRain; //master switch
var config float RainInterval;    //seconds between volleys
var config int RainPerVolley;     //pickups dropped per volley
var config float RainSpread;      //pickups land within this distance of a random path node
var config float RainDropHeight;  //height above a path node that a pickup starts falling from
var config float RainLifeSpan;    //seconds a pickup lasts before it is removed
var config float RainFadeTime;    //final seconds of that life spent shrinking and dimming

var float NextVolleyTime;
var array<PathNode> RainNodes;    //ground path nodes on this map, collected once
var bool bRainNodesBuilt;

event PostBeginPlay()
{
	Super.PostBeginPlay();
	SetTimer(0.5, true);
}

event Timer()
{
	local InvasionPro Game;

	Game = InvasionPro(Level.Game);
	if(Game == None || !bFirstWaveXPRain || !Game.bWaveInProgress)
		return;

	//StartWave-1 is the first wave, the same test as InvasionProMod.PlayEndOfMatchMessage
	if(Game.WaveNum != Game.StartWave - 1)
		return;

	if(Level.TimeSeconds < NextVolleyTime)
		return;

	NextVolleyTime = Level.TimeSeconds + RainInterval;
	SpawnVolley();
}

function BuildRainNodes()
{
	local NavigationPoint N;

	bRainNodesBuilt = true;
	for(N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint)
	{
		if(PathNode(N) != None && !N.IsA('FlyingPathNode'))
			RainNodes[RainNodes.Length] = PathNode(N);
	}
}

function SpawnVolley()
{
	local int i;
	local vector Start, End, HitLocation, HitNormal;
	local ExperiencePickup Drop;

	if(!bRainNodesBuilt)
		BuildRainNodes();
	if(RainNodes.Length == 0)
		return;

	for(i = 0; i < RainPerVolley; i++)
	{
		Start = RainNodes[Rand(RainNodes.Length)].Location;
		Start.X += RandRange(-RainSpread, RainSpread);
		Start.Y += RandRange(-RainSpread, RainSpread);
		Start.Z += RainDropHeight;

		//only drop over solid floor so nothing falls off the map
		End = Start - vect(0,0,1) * (RainDropHeight + 2000);
		if(Trace(HitLocation, HitNormal, End, Start) == None)
			continue;

		Drop = Spawn(class'ExperiencePickup', None, '', Start);
		if(Drop == None)
			continue;

		Drop.InitDroppedPickupFor(None); //falling pickup that settles on the floor
		Drop.bBounce = true;
		Drop.bRainDrop = true;
		Drop.RainLife = RainLifeSpan;
		Drop.RainFadeTime = RainFadeTime;
		Drop.LifeSpan = RainLifeSpan;
	}
}

defaultproperties
{
	bFirstWaveXPRain=True
	RainInterval=1.5
	RainPerVolley=3
	RainSpread=1200.0
	RainDropHeight=800.0
	RainLifeSpan=5.0
	RainFadeTime=1.0
}
