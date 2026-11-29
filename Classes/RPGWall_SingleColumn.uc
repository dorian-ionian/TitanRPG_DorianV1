class RPGWall_SingleColumn extends RPGDestructibleWall
	config(TitanRPG);

var config int SingleColumnSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return SingleColumnSegmentHealth;
}

defaultproperties
{
	SingleColumnSegmentHealth=150
	MaxColumns=1
}
