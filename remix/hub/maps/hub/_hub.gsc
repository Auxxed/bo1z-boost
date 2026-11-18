#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

// REMIX "hub" - Five's elevators go to every map. The game cannot load another map itself (each map is its own page and
// download on the site), so a ride to another map writes one line to the game log, which extension/remix.js watches:
//
//   bo1zhub travel <zone> round <n> points <n> weapons <w,w> perks <p,p>
//
// (LogPrint -> user/main/games_mp.log in OPFS; remix.js starts the engine with g_logSync 1 so the line lands at once).
// The page then opens that map with the same remix and passes the run back in as dvars (hub_round, hub_points,
// hub_weapons, hub_perks), which arrive() applies. On every map but Five a ride back waits at your spawn point.

hub_main_end()
{
	hub_setup();

	// A late start has to be set before the first round starts (the way maps\_zombiemode's quick start does it).
	round = GetDvarInt( #"hub_round" );
	if ( round > 1 )
	{
		level.first_round = false;
		level.round_number = round;
		level.zombie_move_speed = level.round_number * level.zombie_vars["zombie_move_speed_multiplier"];
		for ( i = 1; i < level.round_number; i++ )
		{
			timer = level.zombie_vars["zombie_spawn_delay"];
			if ( timer > 0.08 )
			{
				level.zombie_vars["zombie_spawn_delay"] = timer * 0.95;
			}
			else if ( timer < 0.08 )
			{
				level.zombie_vars["zombie_spawn_delay"] = 0.08;
			}
		}
	}

	level thread hub_on_player_connect();
}

// The elevator script asks for its hint during Five's own setup, which may run before main_end: set up on first use.
hub_setup()
{
	if ( IsDefined( level.hub_maps ) )
	{
		return;
	}
	level.hub_maps = array( "zombie_pentagon", "zombie_theater", "zombie_cod5_factory", "zombie_cod5_prototype",
		"zombie_cod5_asylum", "zombie_cod5_sumpf", "zombie_cosmodrome", "zombie_coast", "zombie_temple", "zombie_moon" );
	level.hub_names = array( "Five", "Kino der Toten", "Der Riese", "Nacht der Untoten", "Verruckt",
		"Shi No Numa", "Ascension", "Call of the Dead", "Shangri-La", "Moon" );
	level.hub_destination = 0;
	level.hub_here = ToLower( GetDvar( #"mapname" ) );
}

// --- Five's elevator switch (maps\zombie_pentagon_elevators.gsc) -------------------------------------------------

hub_use_held( seconds )
{
	wait( seconds );
	return IsDefined( self ) && self UseButtonPressed();
}

hub_next_destination()
{
	hub_setup();
	level.hub_destination = ( level.hub_destination + 1 ) % level.hub_maps.size;
}

hub_destination_is_other_map()
{
	hub_setup();
	return level.hub_destination != 0;
}

hub_destination_hint( cost )
{
	hub_setup();
	destination = "next floor";
	if ( level.hub_destination != 0 )
	{
		destination = level.hub_names[level.hub_destination];
	}
	return "Destination: " + destination + " - tap [{+activate}] to change, hold to ride [Cost: " + cost + "]";
}

// --- leaving -----------------------------------------------------------------------------------------------------

hub_travel( who )
{
	zone = level.hub_maps[level.hub_destination];
	if ( level.hub_here != "zombie_pentagon" )
	{
		zone = "zombie_pentagon";
	}

	players = get_players();
	for ( i = 0; i < players.size; i++ )
	{
		players[i] FreezeControls( true );
		players[i] EnableInvulnerability();
		players[i] thread hub_fade_out();
	}

	// The run, from the rider's point of view (the site is single player).
	player = who;
	if ( !IsDefined( player ) )
	{
		player = players[0];
	}
	weapons = player GetWeaponsListPrimaries();
	perks = [];
	all = array( "specialty_armorvest", "specialty_quickrevive", "specialty_fastreload", "specialty_rof",
		"specialty_longersprint", "specialty_flakjacket", "specialty_deadshot", "specialty_additionalprimaryweapon" );
	for ( i = 0; i < all.size; i++ )
	{
		if ( player HasPerk( all[i] ) )
		{
			perks[perks.size] = all[i];
		}
	}

	wait( 1.5 );
	LogPrint( "bo1zhub travel " + zone + " round " + level.round_number + " points " + player.score +
		" weapons " + hub_join_list( weapons ) + " perks " + hub_join_list( perks ) + "\n" );

	// The page swaps maps from here; if nothing happens (no extension), give control back.
	wait( 30 );
	for ( i = 0; i < players.size; i++ )
	{
		players[i] FreezeControls( false );
		players[i] DisableInvulnerability();
		if ( IsDefined( players[i].hub_fade ) )
		{
			players[i].hub_fade Destroy();
		}
	}
	IPrintLnBold( "The elevator could not reach " + zone + " (is the bo1z-boost extension loaded?)" );
}

hub_join_list( list )
{
	out = "";
	for ( i = 0; i < list.size; i++ )
	{
		if ( i )
		{
			out += ",";
		}
		out += list[i];
	}
	if ( out == "" )
	{
		out = "-";
	}
	return out;
}

hub_fade_out()
{
	self.hub_fade = NewClientHudElem( self );
	self.hub_fade.x = 0;
	self.hub_fade.y = 0;
	self.hub_fade.horzAlign = "fullscreen";
	self.hub_fade.vertAlign = "fullscreen";
	self.hub_fade.foreground = true;
	self.hub_fade SetShader( "black", 640, 480 );
	self.hub_fade.alpha = 0;
	self.hub_fade FadeOverTime( 1.2 );
	self.hub_fade.alpha = 1;
}

// --- arriving ----------------------------------------------------------------------------------------------------

hub_on_player_connect()
{
	for ( ;; )
	{
		level waittill( "connecting", player );
		player thread hub_player_arrive();
	}
}

hub_player_arrive()
{
	self endon( "disconnect" );
	self waittill( "spawned_player" );
	flag_wait( "all_players_connected" );
	wait( 1 );

	spawn_origin = self.origin;
	if ( GetDvar( #"hub_points" ) != "" )
	{
		self.score = GetDvarInt( #"hub_points" );
		self maps\_zombiemode_score::set_player_score_hud();
		self hub_give_weapons( GetDvar( #"hub_weapons" ) );
		self hub_give_perks( GetDvar( #"hub_perks" ) );
		self IPrintLnBold( "^3The elevator opens on " + level.hub_names[hub_map_index( level.hub_here )] );
	}

	if ( level.hub_here != "zombie_pentagon" )
	{
		level thread hub_return_lift( spawn_origin );
	}

	// Dev: +set hub_test_travel <zone> rides there 5 s after spawning (tests the page hand-off without the elevator).
	test = GetDvar( #"hub_test_travel" );
	if ( test != "" )
	{
		wait( 5 );
		level.hub_destination = hub_map_index( test );
		hub_travel( self );
	}
}

hub_map_index( zone )
{
	for ( i = 0; i < level.hub_maps.size; i++ )
	{
		if ( level.hub_maps[i] == zone )
		{
			return i;
		}
	}
	return 0;
}

// A weapon carries over when this map has it (or it is the upgrade of one it has); the rest stay behind.
hub_weapon_known( weapon )
{
	if ( IsDefined( level.zombie_weapons[weapon] ) )
	{
		return true;
	}
	keys = GetArrayKeys( level.zombie_weapons );
	for ( i = 0; i < keys.size; i++ )
	{
		if ( IsDefined( level.zombie_weapons[keys[i]].upgrade_name ) && level.zombie_weapons[keys[i]].upgrade_name == weapon )
		{
			return true;
		}
	}
	return false;
}

hub_give_weapons( list )
{
	if ( list == "" || list == "-" )
	{
		return;
	}
	weapons = StrTok( list, "," );
	given = [];
	for ( i = 0; i < weapons.size; i++ )
	{
		if ( hub_weapon_known( weapons[i] ) )
		{
			given[given.size] = weapons[i];
		}
	}
	if ( !given.size )
	{
		return;
	}
	primaries = self GetWeaponsListPrimaries();
	for ( i = 0; i < primaries.size; i++ )
	{
		self TakeWeapon( primaries[i] );
	}
	for ( i = 0; i < given.size; i++ )
	{
		if ( maps\_zombiemode_weapons::is_weapon_upgraded( given[i] ) )
		{
			self GiveWeapon( given[i], 0, self maps\_zombiemode_weapons::get_pack_a_punch_weapon_options( given[i] ) );
		}
		else
		{
			self GiveWeapon( given[i] );
		}
		self GiveMaxAmmo( given[i] );
	}
	self SwitchToWeapon( given[0] );
}

// A perk carries over when this map has its machine (its HUD icon and effects belong to the map).
hub_give_perks( list )
{
	if ( list == "" || list == "-" )
	{
		return;
	}
	perks = StrTok( list, "," );
	machines = GetEntArray( "zombie_vending", "targetname" );
	for ( i = 0; i < perks.size; i++ )
	{
		for ( j = 0; j < machines.size; j++ )
		{
			if ( IsDefined( machines[j].script_noteworthy ) && machines[j].script_noteworthy == perks[i] && !self HasPerk( perks[i] ) )
			{
				self maps\_zombiemode_perks::give_perk( perks[i] );
				break;
			}
		}
	}
}

// --- the way back --------------------------------------------------------------------------------------------------

hub_return_lift( origin )
{
	trigger = Spawn( "trigger_radius_use", origin + ( 0, 0, 30 ), 0, 40, 72 );
	trigger SetCursorHint( "HINT_NOICON" );
	cost = 250;
	trigger SetHintString( "Hold [{+activate}] to take the elevator back to Five [Cost: " + cost + "]" );

	for ( ;; )
	{
		trigger waittill( "trigger", who );
		if ( !is_player_valid( who ) || !who hub_use_held( 0.4 ) )
		{
			continue;
		}
		if ( who.score < cost )
		{
			play_sound_at_pos( "no_purchase", trigger.origin );
			continue;
		}
		who maps\_zombiemode_score::minus_to_player_score( cost );
		play_sound_at_pos( "purchase", trigger.origin );
		trigger Delete();
		hub_travel( who );
		return;
	}
}
