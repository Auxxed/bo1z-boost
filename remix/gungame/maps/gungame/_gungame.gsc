#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

// The ladder is built at load from the weapons this map registered (level.zombie_weapons), so it works on every map:
// pistols, SMGs, shotguns, rifles, MGs, snipers, launchers, then the map's wonder weapons, then a Pack-a-Punched
// finale. Each player climbs their own ladder.

main_end()
{
	level.gg_ladder = gg_build_ladder();
	level thread gg_disable_buys();
	level thread gg_on_player_connect();
}

// --- ladder ------------------------------------------------------------------------------------------------------

gg_wonder_weapons()
{
	return array( "ray_gun_zm", "knife_ballistic_zm", "crossbow_explosive_zm", "tesla_gun_zm", "thundergun_zm",
		"freezegun_zm", "humangun_zm", "shrink_ray_zm", "sniper_explosive_zm", "microwavegun_zm" );
}

gg_is_wonder( weapon )
{
	wonders = gg_wonder_weapons();
	for ( i = 0; i < wonders.size; i++ )
	{
		if ( wonders[i] == weapon )
		{
			return true;
		}
	}
	return false;
}

gg_usable( weapon )
{
	if ( maps\_zombiemode_weapons::is_weapon_upgraded( weapon ) || is_placeable_mine( weapon ) || is_offhand_weapon( weapon ) )
	{
		return false;
	}
	if ( WeaponType( weapon ) == "grenade" )
	{
		return false;
	}
	skip = array( "knife", "bowie", "sickle", "monkey", "minigun", "syrette", "equip", "zombie_", "black_hole", "nesting_doll", "quantum" );
	for ( i = 0; i < skip.size; i++ )
	{
		if ( IsSubStr( weapon, skip[i] ) )
		{
			return false;
		}
	}
	return true;
}

// One group per weapon class, each shuffled, a few guns from each so the ladder stays ~16-20 long.
gg_build_ladder()
{
	classes = array( "pistol", "smg", "spread", "rifle", "mg", "sniper", "rocketlauncher" );
	take = array( 2, 3, 2, 4, 2, 1, 1 );
	groups = [];
	for ( c = 0; c < classes.size; c++ )
	{
		groups[c] = [];
	}
	wonders = [];

	keys = GetArrayKeys( level.zombie_weapons );
	for ( i = 0; i < keys.size; i++ )
	{
		weapon = keys[i];
		if ( !gg_usable( weapon ) )
		{
			continue;
		}
		if ( gg_is_wonder( weapon ) )
		{
			wonders[wonders.size] = weapon;
			continue;
		}
		class = WeaponClass( weapon );
		if ( class == "pistol spread" )
		{
			class = "spread";
		}
		for ( c = 0; c < classes.size; c++ )
		{
			if ( classes[c] == class )
			{
				groups[c][groups[c].size] = weapon;
				break;
			}
		}
	}

	ladder = [];
	for ( c = 0; c < classes.size; c++ )
	{
		group = array_randomize( groups[c] );
		for ( i = 0; i < group.size && i < take[c]; i++ )
		{
			ladder[ladder.size] = group[i];
		}
	}
	wonders = array_randomize( wonders );
	for ( i = 0; i < wonders.size; i++ )
	{
		ladder[ladder.size] = wonders[i];
	}

	// Finale: the last gun Pack-a-Punched, when the map has its upgrade.
	if ( ladder.size )
	{
		last = level.zombie_weapons[ladder[ladder.size - 1]];
		if ( IsDefined( last ) && IsDefined( last.upgrade_name ) && last.upgrade_name != "none" )
		{
			ladder[ladder.size] = last.upgrade_name;
		}
	}
	return ladder;
}

gg_kills_needed( tier )
{
	if ( tier == level.gg_ladder.size - 1 )
	{
		return 12; // the finale
	}
	return 3 + Int( tier / 3 );
}

// --- no other guns -----------------------------------------------------------------------------------------------

gg_disable_buys()
{
	// Wall buys: their triggers are set up in maps\_zombiemode_weapons::init (before this hook).
	wall = GetEntArray( "weapon_upgrade", "targetname" );
	for ( i = 0; i < wall.size; i++ )
	{
		wall[i] disable_trigger();
	}

	// The box: hide every chest once the map has placed it, and again whenever it moves or a fire sale shows them.
	flag_wait( "all_players_connected" );
	for ( ;; )
	{
		if ( IsDefined( level.chests ) )
		{
			for ( i = 0; i < level.chests.size; i++ )
			{
				chest = level.chests[i];
				if ( IsDefined( chest.chest_lid ) && IsDefined( chest.chest_box ) )
				{
					chest maps\_zombiemode_weapons::hide_chest();
				}
			}
		}
		wait 1;
	}
}

// --- players -----------------------------------------------------------------------------------------------------

gg_on_player_connect()
{
	for ( ;; )
	{
		level waittill( "connecting", player );
		player thread gg_player();
	}
}

gg_player()
{
	self endon( "disconnect" );
	self waittill( "spawned_player" );
	flag_wait( "all_players_connected" );
	wait 1;

	self.gg_tier = 0;
	self.gg_kills = 0;
	self gg_hud_init();
	self gg_give_tier();

	self thread gg_kill_watch();
	self thread gg_down_watch();
	self thread gg_enforce();
	self thread gg_ammo_watch();
}

gg_weapon()
{
	return level.gg_ladder[self.gg_tier];
}

// The ladder gun's Pack-a-Punched version also counts (Pack-a-Punch stays usable).
gg_upgrade_of( weapon )
{
	if ( IsDefined( level.zombie_weapons[weapon] ) && IsDefined( level.zombie_weapons[weapon].upgrade_name ) )
	{
		return level.zombie_weapons[weapon].upgrade_name;
	}
	return weapon;
}

gg_has_tier_gun()
{
	weapon = self gg_weapon();
	return self HasWeapon( weapon ) || self HasWeapon( gg_upgrade_of( weapon ) );
}

gg_give_tier()
{
	weapon = self gg_weapon();
	upgrade = gg_upgrade_of( weapon );

	// Keep only this gun among the primaries (offhand items, grenades and the knife stay).
	primaries = self GetWeaponsListPrimaries();
	for ( i = 0; i < primaries.size; i++ )
	{
		if ( primaries[i] != weapon && primaries[i] != upgrade )
		{
			self TakeWeapon( primaries[i] );
		}
	}

	if ( self HasWeapon( upgrade ) && upgrade != weapon )
	{
		weapon = upgrade;
	}
	else if ( !self HasWeapon( weapon ) )
	{
		if ( maps\_zombiemode_weapons::is_weapon_upgraded( weapon ) )
		{
			self GiveWeapon( weapon, 0, self maps\_zombiemode_weapons::get_pack_a_punch_weapon_options( weapon ) );
		}
		else
		{
			self GiveWeapon( weapon );
		}
	}
	self GiveMaxAmmo( weapon );
	self SwitchToWeapon( weapon );
	self gg_hud_update();
}

gg_kill_watch()
{
	self endon( "disconnect" );
	level endon( "end_game" );
	for ( ;; )
	{
		self waittill( "zom_kill" );
		if ( self maps\_laststand::player_is_in_laststand() )
		{
			continue;
		}
		self.gg_kills++;
		if ( self.gg_kills < gg_kills_needed( self.gg_tier ) )
		{
			self gg_hud_update();
			continue;
		}

		if ( self.gg_tier == level.gg_ladder.size - 1 )
		{
			self gg_win();
			return;
		}
		self.gg_tier++;
		self.gg_kills = 0;
		self PlayLocalSound( "zmb_cha_ching" );
		self gg_give_tier();
	}
}

// Going down costs a gun (Gun Game's humiliation), applied when you are back up.
gg_down_watch()
{
	self endon( "disconnect" );
	level endon( "end_game" );
	for ( ;; )
	{
		self waittill( "player_downed" );
		if ( self.gg_tier > 0 )
		{
			self.gg_tier--;
		}
		self.gg_kills = 0;
		self waittill( "player_revived" );
		wait 0.5;
		self gg_give_tier();
	}
}

// The game hands out guns in places we do not hook (the last-stand pistol after revive, power-ups, map scripts):
// put the ladder gun back whenever it goes missing. The Death Machine power-up is allowed while it lasts.
gg_enforce()
{
	self endon( "disconnect" );
	level endon( "end_game" );
	for ( ;; )
	{
		wait 0.5;
		if ( self maps\_laststand::player_is_in_laststand() || self.sessionstate != "playing" )
		{
			continue;
		}
		if ( self HasWeapon( "minigun_zm" ) || self IsSwitchingWeapons() )
		{
			continue;
		}
		primaries = self GetWeaponsListPrimaries();
		if ( !self gg_has_tier_gun() || primaries.size > 1 )
		{
			self gg_give_tier();
		}
	}
}

// Never stuck empty-handed: an empty gun refills after a short wait.
gg_ammo_watch()
{
	self endon( "disconnect" );
	level endon( "end_game" );
	for ( ;; )
	{
		wait 1;
		weapon = self GetCurrentWeapon();
		if ( self gg_has_tier_gun() && self GetAmmoCount( weapon ) == 0 && !is_offhand_weapon( weapon ) )
		{
			wait 2;
			if ( self HasWeapon( weapon ) && self GetAmmoCount( weapon ) == 0 )
			{
				self GiveMaxAmmo( weapon );
			}
		}
	}
}

gg_win()
{
	players = get_players();
	for ( i = 0; i < players.size; i++ )
	{
		players[i] IPrintLnBold( "^3" + self.playername + "^7 won Gun Game on round " + level.round_number + "!" );
	}
	self.gg_hud SetText( "^3GUN GAME COMPLETE" );
	wait 5;
	level notify( "end_game" );
}

// --- HUD ---------------------------------------------------------------------------------------------------------

gg_hud_init()
{
	self.gg_hud = NewClientHudElem( self );
	self.gg_hud.alignX = "left";
	self.gg_hud.alignY = "top";
	self.gg_hud.horzAlign = "left";
	self.gg_hud.vertAlign = "top";
	self.gg_hud.x = 12;
	self.gg_hud.y = 12;
	self.gg_hud.fontScale = 1.4;
	self.gg_hud.alpha = 1;
	self.gg_hud.hidewheninmenu = true;
	self.gg_hud.foreground = true;
}

gg_hud_update()
{
	if ( !IsDefined( self.gg_hud ) )
	{
		return;
	}
	needed = gg_kills_needed( self.gg_tier );
	self.gg_hud SetText( "^1GUN GAME^7  gun " + ( self.gg_tier + 1 ) + "/" + level.gg_ladder.size + "  kills " + self.gg_kills + "/" + needed );
}
