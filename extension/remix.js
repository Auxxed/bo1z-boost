// Remixes: our own fs_mods mods on the stock maps (remix/<name>/, bundled into remix-files.js by tools/build-remix.py).
//
// The site only offers the mods a pack ships (play.js packMods), so this does what it does for those, by hand:
// 1. writes the mod's files into this map's OPFS pack (<opfs>/files/mods/<name>/..., names lowercase like the site's
//    downloader stores them: the engine's WasmFS lookup is case-insensitive via lowercase), plus the site's mods/_stack
//    hook files (normally only in the horde download), fetched from the site so they stay in step with the engine;
// 2. adds "+set fs_mods <name>" to the engine's start line through engine.js's test hook (__headlessInput +
//    __kisakParity.commands, spliced in just before +devmap; nothing else on the site reads either global).
//
// Pick a remix with ?remix=<name> (bo1z --remix <name>); it sticks for this tab, so quitting to map select and
// picking another map keeps it. ?remix=0 turns it off.
(() => {
  const remixes = globalThis.__bo1zRemixes ?? {};
  const query = new URLSearchParams(location.search).get('remix');
  try {
    if (query === '0' || query === '') sessionStorage.removeItem('bo1z-remix');
    else if (query) sessionStorage.setItem('bo1z-remix', query);
  } catch {}
  let name = null;
  try { name = sessionStorage.getItem('bo1z-remix'); } catch {}
  if (!name) return;
  if (!Object.hasOwn(remixes, name)) { console.warn(`[bo1z-boost] unknown remix '${name}'`); return; }

  // Same OPFS namespace rule as the site's maps.js: Five is 'pack', every other map 'pack-<slug>'.
  const slug = location.pathname.replace(/\/+$/, '').split('/').pop();
  if (!slug || slug === 'bo1z') return; // the map select page starts no engine
  const opfs = slug === 'five' ? 'pack' : 'pack-' + slug;

  const STACK = ['_modstack.gsc', '_zombiemode_ffotd.gsc', 'zombie_pentagon_ffotd.gsc'];
  const stackUrl = file => new URL(`/bo1z/pack/mods/_stack/maps/${file}`, location.origin).href;

  async function write(base, path, text) {
    const parts = path.toLowerCase().split('/').filter(p => p && p !== '.' && p !== '..');
    if (!parts.length) return;
    let dir = base;
    for (const part of parts.slice(0, -1)) dir = await dir.getDirectoryHandle(part, { create: true });
    const out = await (await dir.getFileHandle(parts.at(-1), { create: true })).createWritable();
    await out.write(text);
    await out.close();
  }

  globalThis.__bo1zRemixReady = (async () => {
    const root = await navigator.storage.getDirectory();
    const base = await (await root.getDirectoryHandle(opfs, { create: true })).getDirectoryHandle('files', { create: true });
    const stack = await Promise.all(STACK.map(async file => {
      const response = await fetch(stackUrl(file));
      if (!response.ok) throw new Error(`${file}: HTTP ${response.status}`);
      return [`mods/_stack/maps/${file}`, await response.text()];
    }));
    for (const [path, text] of stack) await write(base, path, text);
    for (const [path, text] of Object.entries(remixes[name])) await write(base, `mods/${name}/${path}`, text);
    console.info(`[bo1z-boost] remix '${name}' written to OPFS ${opfs}`);
  })().catch(error => console.error('[bo1z-boost] remix', error));

  // Map travel (remix/hub): the game asks for another map by writing "bo1zhub travel <zone> round <n> points <n>
  // weapons <a,b> perks <a,b>" to its log (LogPrint -> OPFS user/main/games_mp.log; g_logSync 1 writes it at once).
  // This page then opens that map with the same remix, the run handed over as hub_* dvars and the start skipped.
  const SLUGS = { zombie_pentagon: 'five', zombie_theater: 'kino', zombie_cod5_factory: 'riese',
    zombie_cod5_prototype: 'nacht', zombie_cod5_asylum: 'verruckt', zombie_cod5_sumpf: 'shinonuma',
    zombie_cosmodrome: 'ascension', zombie_coast: 'cotd', zombie_temple: 'shangrila', zombie_moon: 'moon' };
  const commands = ['+set', 'fs_mods', name, '+set', 'g_logSync', '1'];
  let arrival = null;
  try { arrival = JSON.parse(sessionStorage.getItem('bo1z-hub-arrival')); sessionStorage.removeItem('bo1z-hub-arrival'); } catch {}
  if (arrival && typeof arrival === 'object') {
    for (const key of ['round', 'points', 'weapons', 'perks']) {
      if (arrival[key] !== undefined && arrival[key] !== null) {
        commands.push('+set', 'hub_' + key, String(arrival[key]));
      }
    }
    globalThis.__kisakLandingPick = true; // play.js: start as soon as the pack is ready, like a pick on the map select page
    console.info('[bo1z-boost] arrived by elevator', arrival);
  }

  async function logFile() {
    const root = await navigator.storage.getDirectory();
    const main = await (await root.getDirectoryHandle('user')).getDirectoryHandle('main');
    return (await main.getFileHandle('games_mp.log')).getFile();
  }
  (async () => {
    let seen = 0;
    try { seen = (await logFile()).size; } catch {} // older sessions' lines are not ours
    for (;;) {
      await new Promise(resolve => setTimeout(resolve, 1000));
      let file;
      try { file = await logFile(); } catch { continue; }
      if (file.size < seen) seen = 0; // log restarted
      if (file.size === seen) continue;
      const text = await file.slice(seen).text();
      seen = file.size;
      const m = /bo1zhub travel (\S+) round (\d+) points (-?\d+) weapons (\S+) perks (\S+)/.exec(text);
      if (!m || !Object.hasOwn(SLUGS, m[1])) continue;
      const next = { round: m[2], points: m[3], weapons: m[4], perks: m[5] };
      try { sessionStorage.setItem('bo1z-hub-arrival', JSON.stringify(next)); } catch {}
      console.info(`[bo1z-boost] elevator to ${m[1]}`, next);
      location.assign(new URL(`/bo1z/${SLUGS[m[1]]}?remix=${encodeURIComponent(name)}`, location.origin).href);
      return;
    }
  })();

  // Dev: extra start-line commands, e.g. sessionStorage['bo1z-remix-extra'] = '["+set","hub_test_travel","zombie_theater"]'.
  try { commands.push(...(JSON.parse(sessionStorage.getItem('bo1z-remix-extra')) ?? []).map(String)); } catch {}

  globalThis.__headlessInput = true;
  globalThis.__kisakParity = { commands };
  console.info(`[bo1z-boost] remix '${name}' enabled`, commands.join(' '));
})();
