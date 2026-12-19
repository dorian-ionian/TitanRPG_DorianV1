class Ability_Awareness extends RPGAbility;

//Client
var Interaction_Awareness Interaction;
var array<Pawn> Enemies;
var bool bDebugLog; //copied from the server's MutTitanRPG.bDebugLog; logs the level this client sees

replication {
	reliable if(Role == ROLE_Authority)
		ClientCreateInteraction, bDebugLog;
}

simulated function ClientCreateInteraction()
{
	local PlayerController PC;

    if(Level.NetMode != NM_DedicatedServer) {
        if(Interaction == None) {
            PC = Level.GetLocalPlayerController();
            if(PC == None) {
                return;
            }

            Interaction = Interaction_Awareness(
                PC.Player.InteractionMaster.AddInteraction(
                    class'MutTitanRPG'.default.PackageName $ ".Interaction_Awareness", PC.Player));

            Interaction.Ability = Self;
            
            SetTimer(1.0, true);
        }
    }
}

simulated function Timer() {
    local PlayerController PC;
    local Pawn P;
    local int i;
    
    if(Interaction != None) {
        if(bDebugLog)
            Log("TitanRPG: Awareness client AbilityLevel=" $ AbilityLevel $ " interaction=" $ Interaction, 'TitanRPG');

        Enemies.Length = 0;
        
        PC = Level.GetLocalPlayerController();
        if(PC != None && PC.Pawn != None && PC.Pawn.Health > 0) {
            if(Interaction.GlobalInteraction == None) {
                //Interaction_Global may have been added after this interaction
                //was created, so look it up again.
                for(i = 0; i < PC.Player.LocalInteractions.Length; i++) {
                    if(PC.Player.LocalInteractions[i].IsA('Interaction_Global')) {
                        Interaction.GlobalInteraction = Interaction_Global(PC.Player.LocalInteractions[i]);
                        break;
                    }
                }
            }
            
            foreach DynamicActors(class'Pawn', P) {
                if(P.GetTeamNum() != 255 && P.GetTeamNum() == PC.GetTeamNum()) {
                    continue;
                }
                
                if(P.DrivenVehicle != None) {
                    continue;
                }
            
                if(P.IsA('Vehicle') && ((!Vehicle(P).bDriving && !Vehicle(P).bAutoTurret) || Vehicle(P).GetVehicleBase() != None)) {
                    continue;
                }
                
                if(Interaction.GlobalInteraction != None && Interaction.GlobalInteraction.IsFriendlyPawn(P)) {
                    continue;
                }

                Enemies[Enemies.Length] = P;
            }
        }
    }
}

function ModifyPawn(Pawn Other) {
    Super.ModifyPawn(Other);

    if(Role == ROLE_Authority) {
        bDebugLog = class'MutTitanRPG'.static.Instance(Level).bDebugLog;
        ClientCreateInteraction();
    }
}

simulated event Destroyed() {
    if(Interaction != None) {
        Interaction.Master.RemoveInteraction(Interaction);
        Interaction = None;
    }

    Super.Destroyed();
}

defaultproperties {
	AbilityName="Awareness"
	Description="Informs you of your enemies' health."
	LevelDescription(0)="At level 1, a health bar will be displayed above the heads of enemies."
	LevelDescription(1)="At level 2, each enemy's health bar also shows their HP and health percentage."
	StartingCost=20
	CostAddPerLevel=5
	MaxLevel=2
	Category=class'AbilityCategory_Misc'
}
