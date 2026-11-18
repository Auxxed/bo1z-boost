// REMIX "gungame" - Gun Game on any stock map: every kill streak swaps your gun for the next one up the ladder,
// the box and wall buys are off, going down knocks you back a gun. Finish the last gun to win.
// Registered through the site's fs_mods hook stack (mods/_stack/maps/_modstack.gsc).

register()
{
	maps\_modstack::add( "_zombiemode_ffotd::main_end", maps\gungame\_gungame::main_end );
}
