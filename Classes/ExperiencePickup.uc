class ExperiencePickup extends TournamentPickUp placeable config(TitanRPG);

var() config int MinExperienceAmount;
var() config int MaxExperienceAmount;

//set by RPGExperienceRain on the pickups it drops during the first wave
var bool bRainDrop;
var float RainLife;      //seconds before the pickup is removed
var float RainFadeTime;  //final seconds of RainLife used to shrink and dim it
var float RainAge;
var int RainBounces;     //bounces done so far on the way down
var float RainBounceSpeed;
var bool bRainDebug;     //set by RPGExperienceRain when its bDebugLog is on
var bool bBouncePending; //set in Landed, launched from Tick

//rain settings are set on the server before the first replication, and clients use them to simulate the same fall
replication
{
	reliable if(bNetInitial && Role == ROLE_Authority)
		bRainDrop, bRainDebug, RainLife, RainFadeTime, RainBounceSpeed;
}

//the stock FallingPickup state inherits the parent's Touch, which can't award this pickup,
//so dropped pickups go straight to our Pickup state
function InitDroppedPickupFor(Inventory Inv)
{
	Super.InitDroppedPickupFor(Inv);
	GotoState('Pickup');
}

//bounce a rain drop twice before it settles; the engine's bBounce is not used for these
event Landed(Vector HitNormal)
{
	if(bRainDebug)
		Log("RPGExperienceRain: drop landed on" @ Role @ "at" @ Location @ "bounces so far" @ RainBounces @ "physics" @ Physics);
	if(bRainDrop && RainBounces < 2)
	{
		RainBounces++;
		bBouncePending = true; //launched from Tick, since physics is reset after Landed returns
		return;
	}
	Super.Landed(HitNormal);
}

event Tick(float DeltaTime)
{
	local float Fade;

	if(bBouncePending)
	{
		bBouncePending = false;
		SetBase(None); //still standing on the floor otherwise, so the upward velocity is ignored
		Velocity = vect(0,0,1) * RainBounceSpeed / RainBounces;
		SetPhysics(PHYS_Falling);
		if(bRainDebug)
			Log("RPGExperienceRain: drop launched on" @ Role @ "velocity" @ Velocity @ "physics" @ Physics);
	}

	if(!bRainDrop)
		return;

	RainAge += DeltaTime;
	//the server removes the pickup through LifeSpan, which isn't replicated, so each client removes its own copy
	if(Role < ROLE_Authority && RainAge >= RainLife)
	{
		Destroy();
		return;
	}
	if(RainAge < RainLife - RainFadeTime)
		return;

	Fade = FMax(0.01, (RainLife - RainAge) / RainFadeTime);
	SetDrawScale(Default.DrawScale * Fade);
	ScaleGlow = Default.ScaleGlow * Fade;
}

/* DetourWeight()
value of this path to take a quick detour (usually 0, used when on route to distant objective, but want to grab inventory for example)
*/
function float DetourWeight(Pawn Other,float PathWeight)
{
	if ( (Other.Controller.Enemy != None) && (Level.TimeSeconds - Other.Controller.LastSeenTime < 1) )
		return 0;
	
	return 0.15/PathWeight;
}

event float BotDesireability(Pawn Bot)
{
	if(Bot.Controller.bHuntPlayer)
		return 0;

	return MaxDesireability;
}

auto state Pickup
{
	function Touch( actor Other )
	{
        local Pawn P;
		local RPGPlayerReplicationInfo RPRI;

		if ( Role == ROLE_Authority && ValidTouch(Other) ) //clients only simulate the drop, so only the server awards XP
		{
			P = Pawn(Other);
            RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(P.Controller);
			if(RPRI != None)
			{
				RPRI.AwardExperience(int(randrange(MinExperienceAmount,MaxExperienceAmount)));
				AnnouncePickup(P);
				SetRespawn();
			}
		}
	}
}

defaultproperties
{
    MinExperienceAmount=5
    MaxExperienceAmount=10
    PickupMessage="Experience "
    RespawnTime=60
    MaxDesireability=0.9
    RainBounceSpeed=250
    RemoteRole=ROLE_DumbProxy
    AmbientGlow=128
    CollisionRadius=32.000000
    CollisionHeight=23.000000
    Mass=10.000000
    Physics=PHYS_Rotating
	RotationRate=(Yaw=24000)
    DrawScale=0.07
    PickupSound=sound'PickupSounds.AdrenelinPickup'
    PickupForce="AdrenelinPickup"  // jdf
    DrawType=DT_StaticMesh
    StaticMesh=StaticMesh'XPickups_rc.AdrenalinePack'
    Skins(0)=Texture'TitanRPG_DorianV1.PickupStatics.Experience'
    Skins(1)=Combiner'TitanRPG_DorianV1.Disco.Combiner3'
    Style=STY_AlphaZ
    ScaleGlow=0.6
    CullDistance=+5500.0
}
