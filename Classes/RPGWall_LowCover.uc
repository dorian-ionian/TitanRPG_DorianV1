class RPGWall_LowCover extends RPGDestructibleWall
	config(TitanRPG);

var config int LowCoverSegmentHealth;

function int ConfiguredSegmentHealth()
{
	return LowCoverSegmentHealth;
}

defaultproperties
{
	LowCoverSegmentHealth=150
	MaxWallHeight=56.000000
	MaxRowsPerColumn=2
}
