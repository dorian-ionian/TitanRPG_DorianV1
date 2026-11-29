class RPGWall_Thick extends RPGDestructibleWall
	config(TitanRPG);

var config int ThickSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return ThickSegmentHealth;
}

defaultproperties
{
	ThickSegmentHealth=150
	WallThicknessFactor=0.6
}
