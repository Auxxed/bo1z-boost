// REMIX "hub" - Five's elevators go to every other map (maps\zombie_pentagon_elevators.gsc), each other map has a
// ride back at your spawn, and your round, points, guns and perks come with you (maps\hub\_hub.gsc).
// Registered through the site's fs_mods hook stack (mods/_stack/maps/_modstack.gsc).

register()
{
	maps\_modstack::add( "_zombiemode_ffotd::main_end", maps\hub\_hub::hub_main_end );
}
