//Damage Types that have custom weapon stat entries for "F3" (such as Lightning Rod, Ultima etc)
class RPGDamageType extends DamageType
    abstract;

var class<Weapon> StatWeapon;

//Hits and kills with this damage type earn no weapon proficiency for the held weapon
var bool bNoWeaponCredit;

defaultproperties {
}
