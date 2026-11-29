class RPGWall_Tough extends RPGDestructibleWall
	config(TitanRPG);

var config int ToughSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return ToughSegmentHealth;
}

defaultproperties
{
	ToughSegmentHealth=150
	WallLifetime=600.000000
}
