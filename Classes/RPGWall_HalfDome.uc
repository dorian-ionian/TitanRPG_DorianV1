class RPGWall_HalfDome extends RPGDestructibleWall
	config(TitanRPG);

var config int HalfDomeSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return HalfDomeSegmentHealth;
}

defaultproperties
{
	HalfDomeSegmentHealth=150
	ArcBulgeFactor=0.6
	MaxWallHeight=256.000000
}
