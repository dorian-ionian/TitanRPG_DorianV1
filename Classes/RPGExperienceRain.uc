//Rains ExperiencePickups across the whole map during the first wave of InvasionPro.
//Spawned by MutTitanRPG on the server only.
class RPGExperienceRain extends Info config(TitanRPG);

var config bool bFirstWaveXPRain; //master switch
var config float RainInterval;    //seconds between volleys
var config int RainPerVolley;     //pickups dropped per volley
var config float RainDropHeight;  //height above the top of the map that a pickup starts falling from
var config float RainLifeSpan;    //seconds a pickup lasts before it is removed
var config float RainFadeTime;    //final seconds of that life spent shrinking and dimming
var config bool bDebugLog;        //logs the map bounds and how many pickups each volley placed

var float NextVolleyTime;
var vector RainMin, RainMax;      //bounds of the map, from its navigation points
var bool bRainBoundsBuilt, bRainBoundsValid;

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

function BuildRainBounds()
{
	local NavigationPoint N;
	local bool bFirst;

	bRainBoundsBuilt = true;
	bFirst = true;
	for(N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint)
	{
		if(bFirst)
		{
			RainMin = N.Location;
			RainMax = N.Location;
			bFirst = false;
		}
		else
		{
			RainMin.X = FMin(RainMin.X, N.Location.X);
			RainMin.Y = FMin(RainMin.Y, N.Location.Y);
			RainMin.Z = FMin(RainMin.Z, N.Location.Z);
			RainMax.X = FMax(RainMax.X, N.Location.X);
			RainMax.Y = FMax(RainMax.Y, N.Location.Y);
			RainMax.Z = FMax(RainMax.Z, N.Location.Z);
		}
	}
	bRainBoundsValid = !bFirst;

	if(bDebugLog)
		Log("RPGExperienceRain: map bounds" @ RainMin @ RainMax @ "valid" @ bRainBoundsValid);
}

function SpawnVolley()
{
	local int i, Try, Placed;
	local vector Start, End, HitLocation, HitNormal;
	local ExperiencePickup Drop;
	local bool bFound;

	if(!bRainBoundsBuilt)
		BuildRainBounds();
	if(!bRainBoundsValid)
		return;

	Placed = 0;
	for(i = 0; i < RainPerVolley; i++)
	{
		//random points inside the map box can miss the playable area, so retry a few times
		bFound = false;
		for(Try = 0; Try < 10 && !bFound; Try++)
		{
			Start.X = RandRange(RainMin.X, RainMax.X);
			Start.Y = RandRange(RainMin.Y, RainMax.Y);
			Start.Z = RainMax.Z + RainDropHeight;

			//only drop onto something solid so nothing falls off the map
			End = Start - vect(0,0,1) * (Start.Z - RainMin.Z + 2000);
			bFound = Trace(HitLocation, HitNormal, End, Start) != None;
		}
		if(!bFound)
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
		Placed++;
	}

	if(bDebugLog)
		Log("RPGExperienceRain: volley placed" @ Placed @ "of" @ RainPerVolley);
}

defaultproperties
{
	bFirstWaveXPRain=True
	RainInterval=1.5
	RainPerVolley=3
	RainDropHeight=800.0
	RainLifeSpan=5.0
	RainFadeTime=1.0
	bDebugLog=False
}
