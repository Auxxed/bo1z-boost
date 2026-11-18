// REMIX "hello" - smoke test for bo1z-boost remixes: proves the extension can add a mod the site never shipped.
// Registered through the site's fs_mods hook stack (mods/_stack/maps/_modstack.gsc).

register()
{
	maps\_modstack::add( "_zombiemode_ffotd::main_end", maps\hello\_hello::main_end );
}
