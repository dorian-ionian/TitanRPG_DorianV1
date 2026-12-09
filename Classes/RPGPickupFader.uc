//Plays a spawned pickup's respawn effect just before its lifetime ends and the stock pickup starts fading out.
class RPGPickupFader extends Info;

var Pickup FadingPickup;

function Init(Pickup P, float Lifetime) {
    FadingPickup = P;
    //Finish the effect as the pickup's own lifetime timer starts the fade.
    SetTimer(FMax(0.1, Lifetime - P.RespawnEffectTime), false);
}

function Timer() {
    if (FadingPickup != None) {
        FadingPickup.RespawnEffect();
    }
    Destroy();
}
