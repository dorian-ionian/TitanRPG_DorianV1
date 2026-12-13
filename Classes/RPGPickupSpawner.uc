//Spawns pickups at random path nodes.
class RPGPickupSpawner extends Info
    config(TitanRPG);

var config int SpawnDelay; //spawn a pickup every this many seconds - zero disables

var config int AdreanlineSpawnAmount;
var config int MaxAdrenalinePickups;
var array<AdrenalinePickup> CurrentAdrenPickups;

var config int MaxPickups;
var config bool bPathnodePercentageSpawning; //if true, the pickup cap is PathnodePercentage of the eligible path nodes and MaxPickups is ignored
var config int PathnodePercentage;
var int PickupCap;

struct PickupChance {
    var class<Pickup> PickupClass;
    var int Chance;
};

var config array<PickupChance> AvailablePickups;
var int TotalPickupChance; // precalculated total Chance of all pickups
var array<Pickup> CurrentPickups;

var config float PickupLifetime;
var config float PickupMinSpacing; //no new pickup spawns within this radius of another pickup
var config StaticMesh PickupStatic;
var config float PickupDrawScale;
var config float AmmoRadius; //distance from a weapon pickup to each of its three falling ammo pickups
var config bool bDebugLog; //logs which weapon ammo path ran (triangle, OmniAmmo fallback, or none)
var config bool bSpawnWeaponAmmo; //set False to stop spawning ammo and OmniAmmo beside weapon pickups

var array<PathNode> PathNodes;

var MutTitanRPG RPGMut;
var bool bAdrenaline, bPickups;

event PostBeginPlay() {
    local class<RPGArtifactPickup> ArtifactPickupClass;
    local AdrenalinePickup AdrenPickup;
    local NavigationPoint N;
    local int x;

    Super.PostBeginPlay();
    
    RPGMut = MutTitanRPG(Owner);

    //Validate pickups
    x = 0;
    while(x < AvailablePickups.Length) {
        if(AvailablePickups[x].PickupClass == None) {
            AvailablePickups.Remove(x, 1);
        } else {
            ArtifactPickupClass = class<RPGArtifactPickup>(AvailablePickups[x].PickupClass);
            if(
                ArtifactPickupClass != None &&
                    (!RPGMut.GameSettings.bAllowArtifacts ||
                    !RPGMut.GameSettings.AllowArtifact(class<RPGArtifact>(ArtifactPickupClass.default.InventoryType)))
            ) {
                AvailablePickups.Remove(x, 1);
            } else {
                x++;
            }
        }
    }

    if(AdreanlineSpawnAmount > 0) {
        //Count how many adrenaline pickups are already on the map
        x = 0;
        foreach AllActors(class'AdrenalinePickup', AdrenPickup) {
            x++;
        }

        //Only spawn as many as required to achieve the spawn amount
        MaxAdrenalinePickups = Max(0, MaxAdrenalinePickups - x);

        Log("Found " $ x $ " adrenaline pickups on the map, set MaxAdrenalinePickups to " $ MaxAdrenalinePickups, 'TitanRPG');
    }

    bPickups = (SpawnDelay > 0 && (bPathnodePercentageSpawning || MaxPickups > 0) && AvailablePickups.Length > 0);
    bAdrenaline = (SpawnDelay > 0 && AdreanlineSpawnAmount > 0);

    if(bPickups || bAdrenaline) {
        for(N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint) {
            if (PathNode(N) != None && !N.IsA('FlyingPathNode')) {
                PathNodes[PathNodes.length] = PathNode(N);
            }
        }

        if(PathNodes.Length == 0) {
            Warn("No eligible path nodes have been found - artifact / adrenaline spwaning disabled!");
            Destroy();
            return;
        }

        if(bPickups) {
            if(bPathnodePercentageSpawning) {
                PickupCap = Max(1, PathNodes.Length * PathnodePercentage / 100);
            } else {
                PickupCap = MaxPickups;
            }

            for(x = 0; x < AvailablePickups.length; x++) {
                TotalPickupChance += AvailablePickups[x].Chance;
            }
        }

        SetTimer(SpawnDelay, true);
    } else {
        Destroy();
    }
}

function Timer() {
    local int x;

    //Adrenaline
    if(bAdrenaline) {
        for (x = 0; x < CurrentAdrenPickups.length; x++)  {
            if (CurrentAdrenPickups[x] == None) {
                CurrentAdrenPickups.Remove(x, 1);
                x--;
            }
        }
        
        for(x = 0; CurrentAdrenPickups.length < MaxAdrenalinePickups && x < AdreanlineSpawnAmount; x++) {
            SpawnAdrenaline();
        }
    }

    //Pickups
    if(bPickups) {
        for (x = 0; x < CurrentPickups.length; x++) {
            if (CurrentPickups[x] == None) {
                CurrentPickups.Remove(x, 1);
                x--;
            }
        }

        if(CurrentPickups.length < PickupCap) {
            SpawnRandomPickup();
        }
    }
}

//RadiusActors ignores line of sight, so pickups behind geometry are still found
function bool NodeHasPickup(PathNode N, class<Actor> ForWhat) {
    local Pickup P;
    local bool bFound;

    bFound = false;
    foreach N.RadiusActors(class'Pickup', P, PickupMinSpacing) {
        bFound = true;
    }
    return bFound;
}

function PathNode FindSpawnLocation(class<Actor> ForWhat) {
    local PathNode PathNode;
    local int i;

    for(i = 0; i < 20; i++) {
        PathNode = PathNodes[Rand(PathNodes.Length)];

        if(!NodeHasPickup(PathNode, ForWhat)) {
            return PathNode;
        }
    }
    return None;
}

function SpawnAdrenaline() {
    local PathNode PathNode;
    local AdrenalinePickup APickup;

    PathNode = FindSpawnLocation(class'XPickups.AdrenalinePickup');
    if(PathNode != None) {
        APickup = spawn(class'XPickups.AdrenalinePickup', , , PathNode.Location);
        
        if (APickup == None) {
            return;
        }

        APickup.RespawnEffect();
        APickup.RespawnTime = 0.0;
        APickup.AddToNavigation();
        CurrentAdrenPickups[CurrentAdrenPickups.length] = APickup;
    }
}

function int GetRandomPickupIndex() {
    local int i;
    local int Chance;

    Chance = Rand(TotalPickupChance);
    for (i = 0; i < AvailablePickups.Length; i++) {
        Chance -= AvailablePickups[i].Chance;
        if (Chance < 0) {
            return i;
        }
    }
}

function SpawnRandomPickup() {
    local Sync_SpawnedPickup Sync;
    local int Index;
    local PathNode PathNode;
    local Pickup APickup;

    Index = GetRandomPickupIndex();

    PathNode = FindSpawnLocation(AvailablePickups[Index].PickupClass);
    if(PathNode != None) {
        APickup = Spawn(AvailablePickups[Index].PickupClass, Self,, PathNode.Location);
        if (APickup != None) {
            if(PickupStatic != None) {
                Sync = class'Sync_SpawnedPickup'.static.Sync(APickup, PickupStatic, PickupDrawScale);
                Sync.LifeSpan = PickupLifetime * 2.0;
            }
            
            APickup.RespawnEffect();
            APickup.RespawnTime = 0.0;
            APickup.AddToNavigation();
            APickup.bDropped = True;
            APickup.SetTimer(PickupLifetime, false);
            Spawn(class'RPGPickupFader', Self).Init(APickup, PickupLifetime);
            
            CurrentPickups[CurrentPickups.length] = APickup;

            if (bSpawnWeaponAmmo && WeaponPickup(APickup) != None) {
                SpawnWeaponAmmo(APickup);
            }
        }
    }
}

//Returns the ammo pickup class of a weapon's first fire mode, read from class defaults so no weapon has to be spawned
function class<Pickup> WeaponAmmoPickupClass(class<Weapon> WeaponClass) {
    local int m;

    for (m = 0; m < 2; m++) {
        if (WeaponClass.default.FireModeClass[m] != None &&
            WeaponClass.default.FireModeClass[m].default.AmmoClass != None &&
            WeaponClass.default.FireModeClass[m].default.AmmoClass.default.PickupClass != None) {
            return WeaponClass.default.FireModeClass[m].default.AmmoClass.default.PickupClass;
        }
    }
    return None;
}

//Spawns three ammo pickups in a triangle around a weapon pickup. They fall, but the weapon pickup stays put.
//If no ammo can be spawned, one OmniAmmoPickup is spawned next to the weapon instead.
function SpawnWeaponAmmo(Pickup WeaponPick) {
    local class<Pickup> AmmoClass;
    local Pickup AmmoPick;
    local vector Offset;
    local rotator Dir;
    local int i, Spawned;

    AmmoClass = WeaponAmmoPickupClass(class<Weapon>(WeaponPick.InventoryType));
    if (AmmoClass == None) {
        if (bDebugLog) Log("RPGPickupSpawner: no ammo pickup class for " $ WeaponPick.InventoryType $ ", using OmniAmmo fallback", 'TitanRPG');
    } else {
        for (i = 0; i < 3; i++) {
            //65536 rotator units make a full turn, so 21845 is 120 degrees
            Dir.Pitch = 0;
            Dir.Yaw = i * 21845;
            Dir.Roll = 0;
            Offset = AmmoRadius * vector(Dir);
            AmmoPick = Spawn(AmmoClass, Self,, WeaponPick.Location + Offset);
            if (AmmoPick != None) {
                PrepareFallingAmmo(AmmoPick);
                Spawned++;
            }
        }
    }

    if (Spawned == 0) {
        SpawnOmniFallback(WeaponPick);
    }
}

//Spawns one OmniAmmoPickup beside the weapon. Tries four directions, since one spot may be inside geometry.
function SpawnOmniFallback(Pickup WeaponPick) {
    local Pickup AmmoPick;
    local vector Offset;
    local rotator Dir;
    local float Distance;
    local int i;

    //Clear the weapon and the OmniAmmo crate, so they don't overlap
    Distance = WeaponPick.CollisionRadius + class'OmniAmmoPackV1.OmniAmmoPickup'.default.CollisionRadius + 16;
    for (i = 0; i < 4; i++) {
        //16384 rotator units is a quarter turn
        Dir.Pitch = 0;
        Dir.Yaw = i * 16384;
        Dir.Roll = 0;
        Offset = Distance * vector(Dir);
        AmmoPick = Spawn(class'OmniAmmoPackV1.OmniAmmoPickup', Self,, WeaponPick.Location + Offset);
        if (AmmoPick != None) {
            PrepareFallingAmmo(AmmoPick);
            if (bDebugLog) Log("RPGPickupSpawner: spawned OmniAmmo fallback for " $ WeaponPick.InventoryType $ " at direction " $ i, 'TitanRPG');
            return;
        }
    }
    if (bDebugLog) Log("RPGPickupSpawner: no room for OmniAmmo fallback beside " $ WeaponPick.InventoryType, 'TitanRPG');
}

function PrepareFallingAmmo(Pickup AmmoPick) {
    //Same settings MapPickupSpawner uses so the fall replicates to clients
    AmmoPick.SetPhysics(PHYS_Falling);
    AmmoPick.bOnlyReplicateHidden = false;
    AmmoPick.bOnlyDirtyReplication = false;
    AmmoPick.NetUpdateFrequency = 8;

    AmmoPick.RespawnEffect();
    AmmoPick.RespawnTime = 0.0;
    AmmoPick.bDropped = True;
    AmmoPick.AddToNavigation();
    AmmoPick.SetTimer(PickupLifetime, false);
    Spawn(class'RPGPickupFader', Self).Init(AmmoPick, PickupLifetime);
}

defaultproperties {
    SpawnDelay=15
    MaxPickups=25
    bPathnodePercentageSpawning=True
    PathnodePercentage=50
    AdreanlineSpawnAmount=5
    MaxAdrenalinePickups=25
    
    PickupLifetime=30
    PickupMinSpacing=300
    PickupStatic=None
    PickupDrawScale=1
    AmmoRadius=60
    bSpawnWeaponAmmo=True
}
