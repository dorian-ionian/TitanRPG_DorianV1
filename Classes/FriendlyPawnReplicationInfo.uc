class FriendlyPawnReplicationInfo extends ReplicationInfo config(TitanRPG);

var Pawn Pawn;
var PlayerReplicationInfo Master;

var Interaction_Global Interaction; //client

var bool bMonster;      //summoned monster, drawn as "Owner's Tier Monster"
var int MonsterTier;    //Monster Proficiency tier, 0 = none
var string MonsterTierTitle; //tier word from the server's ini, resolved on the server
var string MonsterDisplayName; //from MonsterNameTable, resolved on the server

//Server-only chat: the pet checks in with its owner and announces kills
var int PetKills;

var config bool bKillDebugLog;
var float NextCheckInTime;
var float NextKillChatTime;
var bool bLowHealthSaid;
var config float ChatMinInterval;
var config float ChatRandomInterval;
var config color ChatColor;
//Tokens: %master% owner name, %hp% HP percent, %victim% killed monster, %kills% kill count
var config array<string> CheckInLines;
var config array<string> KillLines;
var config array<string> LowHealthLines;

replication
{
	reliable if(Role == ROLE_Authority && bNetInitial)
		Master, Pawn;

	reliable if(Role == ROLE_Authority)
		bMonster, MonsterTier, MonsterTierTitle, MonsterDisplayName;
}

event PostBeginPlay()
{
	Super.PostBeginPlay();

	if(Role == ROLE_Authority)
		NextCheckInTime = Level.TimeSeconds + 30.0 + FRand() * 30.0;
}

simulated event PostNetBeginPlay()
{
	local int i;
	local PlayerController PC;

	Super.PostNetBeginPlay();
	
	if(Level.NetMode != NM_DedicatedServer)
	{
		PC = Level.GetLocalPlayerController();
		if(PC != None)
		{
			for(i = 0; i < PC.Player.LocalInteractions.Length; i++)
			{
				if(PC.Player.LocalInteractions[i].IsA('Interaction_Global'))
				{
					Interaction = Interaction_Global(PC.Player.LocalInteractions[i]);
					Interaction.AddFriendlyPawn(Self);
					break;
				}
			}
		}
	}
}

simulated event Tick(float dt)
{
	local PlayerController PC;
	local int i;

	Super.Tick(dt);

	if(Role == ROLE_Authority)
	{
		//A dead summon's body is removed shortly after it dies
		if(Pawn != None && Pawn.Health <= 0 && Pawn.LifeSpan == 0)
			Pawn.LifeSpan = 2.0;

		if(Master == None || Pawn == None || Pawn.Health <= 0)
			Destroy();
		else if(bMonster)
			ServerChatter();
	}
	else if(Interaction == None && Level.NetMode != NM_DedicatedServer)
	{
		//The global interaction may not have existed yet when this actor
		//replicated (e.g. joining a game in progress), so retry until it
		//is found - otherwise this friendly pawn would never be registered
		//and would show up as an enemy in the awareness ability.
		PC = Level.GetLocalPlayerController();
		if(PC != None)
		{
			for(i = 0; i < PC.Player.LocalInteractions.Length; i++)
			{
				if(PC.Player.LocalInteractions[i].IsA('Interaction_Global'))
				{
					Interaction = Interaction_Global(PC.Player.LocalInteractions[i]);
					Interaction.AddFriendlyPawn(Self);
					Disable('Tick');
					break;
				}
			}
		}
	}
}

simulated event Destroyed()
{
	if(Interaction != None)	
		Interaction.RemoveFriendlyPawn(Self);

	Super.Destroyed();
}

function ServerChatter()
{
	local float Frac;

	if(Level.TimeSeconds >= NextCheckInTime)
	{
		NextCheckInTime = Level.TimeSeconds + ChatMinInterval + FRand() * ChatRandomInterval;
		CheckIn();
	}

	Frac = float(Pawn.Health) / float(Max(1, Pawn.HealthMax));
	if(Frac < 0.3)
	{
		if(!bLowHealthSaid)
		{
			bLowHealthSaid = true;
			if(LowHealthLines.Length > 0)
				SayLine(FillLine(LowHealthLines[Rand(LowHealthLines.Length)], HealthPercent(), ""));
		}
	}
	else if(Frac > 0.5)
	{
		bLowHealthSaid = false;
	}
}

// Health can exceed HealthMax after a health boost, so clamp to 0-100.
function int HealthPercent()
{
	return Min(Max(int(100.0 * float(Pawn.Health) / float(Max(1, Pawn.HealthMax)) + 0.5), 0), 100);
}

function CheckIn()
{
	if(CheckInLines.Length > 0)
		SayLine(FillLine(CheckInLines[Rand(CheckInLines.Length)], HealthPercent(), ""));
}

//Replaces the tokens in a configured chat line
function string FillLine(string Line, int Pct, string Victim)
{
	Line = ReplaceToken(Line, "%master%", Master.PlayerName);
	Line = ReplaceToken(Line, "%hp%", string(Pct));
	Line = ReplaceToken(Line, "%victim%", Victim);
	Line = ReplaceToken(Line, "%kills%", string(PetKills));
	return Line;
}

function string ReplaceToken(string S, string Token, string Value)
{
	local string Out;
	local int p;

	p = InStr(S, Token);
	while(p >= 0)
	{
		Out = Out $ Left(S, p) $ Value;
		S = Mid(S, p + Len(Token));
		p = InStr(S, Token);
	}
	return Out $ S;
}

//Called by the pet's controller when this pet makes a kill
function AddKill(Pawn Victim)
{
	local string VictimName;

	PetKills++;

	//A pet that died in the same blast as its victim would report 0% health
	if(Level.TimeSeconds < NextKillChatTime || Pawn == None || Pawn.Health <= 0)
		return;

	NextKillChatTime = Level.TimeSeconds + 8.0;

	if(Victim != None)
		VictimName = class'MonsterNameTable'.static.GetDisplayName(Victim.Class);
	if(VictimName == "")
		VictimName = "something";

	if(KillLines.Length > 0)
		SayLine(FillLine(KillLines[Rand(KillLines.Length)], HealthPercent(), VictimName));
}

//Sends a line from this pet to every player, prefixed with the pet's name
function SayLine(string Line)
{
	local Controller C;
	local string Msg;

	if(Master == None)
		return;

	Msg = class'GameInfo'.static.MakeColorCode(ChatColor) $ MonsterDisplayName $ ": " $ Line;

	for(C = Level.ControllerList; C != None; C = C.NextController)
	{
		if(PlayerController(C) != None)
			PlayerController(C).ClientMessage(Msg, 'Event');
	}
}

defaultproperties
{
	NetUpdateFrequency=1.00
	ChatMinInterval=60.0
	ChatRandomInterval=60.0
	ChatColor=(R=135,G=206,B=250,A=255)
}
