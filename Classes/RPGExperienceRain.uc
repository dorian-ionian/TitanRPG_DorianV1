//Rains ExperiencePickups across the whole map during the first wave of InvasionPro.
//Spawned by MutTitanRPG on the server only.
class RPGExperienceRain extends Info config(TitanRPG);

var config bool bFirstWaveXPRain; //master switch
var config float RainInterval;    //seconds between volleys
var config int RainPerVolley;     //pickups dropped per volley
var config float RainDropHeight;  //height above the top of the map that a pickup starts falling from
var config float RainJitter;      //max distance from a navigation point that a pickup can start above
var config float RainLifeSpan;    //seconds a pickup lasts before it is removed
var config float RainFadeTime;    //final seconds of that life spent shrinking and dimming
var config bool bFirstWaveCountdownRain; //also rain during the countdown before the first wave
var config bool bCountdownRain;   //also rain during the countdown before waves after the first
var config bool bDebugLog;        //logs the map bounds and how many pickups each volley placed

var float NextVolleyTime;
var vector RainMin, RainMax;      //bounds of the map, from its navigation points
var array<vector> RainAnchors;    //navigation point locations, which are on the floor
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
	if(Game == None || !bFirstWaveXPRain)
		return;

	if(Game.bWaveInProgress)
	{
		//StartWave-1 is the first wave, the same test as InvasionProMod.PlayEndOfMatchMessage
		if(Game.WaveNum != Game.StartWave - 1)
			return;
	}
	//the countdown before a wave: WaveNum is already the upcoming wave, so StartWave-1 is the first wave's countdown
	else if(Game.WaveCountDown <= 0)
		return;
	else if(Game.WaveNum < Game.StartWave)
	{
		if(!bFirstWaveCountdownRain)
			return;
	}
	else if(!bCountdownRain)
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
	RainAnchors.Length = 0;
	for(N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint)
	{
		RainAnchors.Length = RainAnchors.Length + 1;
		RainAnchors[RainAnchors.Length - 1] = N.Location;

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
	bRainBoundsValid = RainAnchors.Length > 0;

	if(bDebugLog)
		Log("RPGExperienceRain: map bounds" @ RainMin @ RainMax @ "anchors" @ RainAnchors.Length @ "valid" @ bRainBoundsValid);
}

function SpawnVolley()
{
	local int i, Try, Lift, Placed, Hits;
	local vector Anchor, Start, End, HitLocation, HitNormal, SpawnPoint;
	local ExperiencePickup Drop;
	local bool bFound;

	if(!bRainBoundsBuilt)
		BuildRainBounds();
	if(!bRainBoundsValid)
		return;

	Placed = 0;
	Hits = 0;
	for(i = 0; i < RainPerVolley; i++)
	{
		//start above a random navigation point, offset a little so drops cover the space between them;
		//the offset can still land off the floor, so retry a few times
		bFound = false;
		for(Try = 0; Try < 10 && !bFound; Try++)
		{
			Anchor = RainAnchors[Rand(RainAnchors.Length)];
			Start.X = Anchor.X + RandRange(-RainJitter, RainJitter);
			Start.Y = Anchor.Y + RandRange(-RainJitter, RainJitter);
			Start.Z = RainMax.Z + RainDropHeight;

			//only drop onto something solid so nothing falls off the map
			End = Start - vect(0,0,1) * (Start.Z - RainMin.Z + 2000);
			//a hit right at the start means the start is inside solid geometry (roof or skybox), so the spawn would fail
			bFound = Trace(HitLocation, HitNormal, End, Start) != None && VSize(HitLocation - Start) > 1.0;
		}
		if(!bFound)
			continue;
		Hits++;

		//the high spawn can fail for reasons not visible to the trace, so retry lower, still above the floor
		SpawnPoint = Start;
		Drop = Spawn(class'ExperiencePickup', None, '', SpawnPoint);
		for(Lift = 0; Lift < 4 && Drop == None; Lift++)
		{
			SpawnPoint = HitLocation;
			SpawnPoint.Z += 400.0 / (Lift + 1);
			Drop = Spawn(class'ExperiencePickup', None, '', SpawnPoint);
		}
		if(Drop == None)
		{
			if(bDebugLog)
				Log("RPGExperienceRain: spawn failed at" @ Start @ "floor hit" @ HitLocation);
			continue;
		}
		if(bDebugLog && SpawnPoint != Start)
			Log("RPGExperienceRain: high spawn failed, placed at" @ SpawnPoint);

		Drop.InitDroppedPickupFor(None); //falling pickup that settles on the floor
		Drop.bBounce = true;
		Drop.bRainDrop = true;
		Drop.RainLife = RainLifeSpan;
		Drop.RainFadeTime = RainFadeTime;
		Drop.LifeSpan = RainLifeSpan;
		Placed++;
	}

	if(bDebugLog)
		Log("RPGExperienceRain: volley floor hits" @ Hits @ "spawned" @ Placed @ "of" @ RainPerVolley);
}

defaultproperties
{
	bFirstWaveXPRain=True
	RainInterval=1.5
	RainPerVolley=3
	RainDropHeight=800.0
	RainJitter=500.0
	RainLifeSpan=5.0
	RainFadeTime=1.0
	bFirstWaveCountdownRain=False
	bCountdownRain=False
	bDebugLog=False
}
