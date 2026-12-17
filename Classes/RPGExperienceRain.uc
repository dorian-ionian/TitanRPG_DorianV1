//Rains ExperiencePickups over the human players during the first wave of InvasionPro.
//Spawned by MutTitanRPG on the server only.
class RPGExperienceRain extends Info config(TitanRPG);

var config bool bFirstWaveXPRain; //master switch
var config float RainInterval;    //seconds between volleys
var config int RainPerVolley;     //pickups dropped per volley
var config float RainSpread;      //pickups land within this distance of a player
var config float RainDropHeight;  //height above a player that a pickup starts falling from
var config float RainLifeSpan;    //seconds a pickup lasts before it is removed
var config float RainFadeTime;    //final seconds of that life spent shrinking and dimming

var float NextVolleyTime;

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

function SpawnVolley()
{
	local int i;
	local Pawn P;
	local vector Start, End, HitLocation, HitNormal;
	local ExperiencePickup Drop;

	for(i = 0; i < RainPerVolley; i++)
	{
		P = RandomLivePlayerPawn();
		if(P == None)
			return;

		Start = P.Location;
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

function bool IsLivePlayer(Controller C)
{
	return PlayerController(C) != None && C.Pawn != None && C.Pawn.Health > 0;
}

function Pawn RandomLivePlayerPawn()
{
	local Controller C;
	local int Count, Pick;

	Count = 0;
	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(IsLivePlayer(C))
			Count++;
	}

	if(Count == 0)
		return None;

	Pick = Rand(Count);
	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(IsLivePlayer(C))
		{
			if(Pick == 0)
				return C.Pawn;
			Pick--;
		}
	}
	return None;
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
