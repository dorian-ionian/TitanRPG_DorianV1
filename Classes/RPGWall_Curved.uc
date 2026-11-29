class RPGWall_Curved extends RPGDestructibleWall
	config(TitanRPG);

var config int CurvedSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return CurvedSegmentHealth;
}

defaultproperties
{
	CurvedSegmentHealth=150
	ArcBulgeFactor=0.25
}
