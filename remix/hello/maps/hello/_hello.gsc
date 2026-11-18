main_end()
{
	level thread announce();
}

announce()
{
	wait 10;
	for ( i = 0; i < 3; i++ )
	{
		IPrintLnBold( "^1REMIX^7: custom mod loaded on " + GetDvar( #"mapname" ) );
		wait 4;
	}
}
