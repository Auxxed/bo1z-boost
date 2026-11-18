// A fresh profile (or cleared site data) has no game config, so the engine would start with stock binds.
// Write the saved default binds where the engine keeps its config (OPFS user/players/config.cfg, shared by
// every map) before it boots. An existing config is never touched, so in-game rebinds still stick.
(async () => {
  const binds = globalThis.__bo1zDefaultBinds;
  if (!binds || !navigator.storage?.getDirectory) return;
  try {
    const root = await navigator.storage.getDirectory();
    const user = await root.getDirectoryHandle('user', { create: true });
    const players = await user.getDirectoryHandle('players', { create: true });
    try { await players.getFileHandle('config.cfg'); return; } catch {}
    const file = await players.getFileHandle('config.cfg', { create: true });
    const out = await file.createWritable();
    await out.write(binds);
    await out.close();
    console.info('[bo1z-boost] wrote default keybinds');
  } catch (error) { console.warn('[bo1z-boost] default keybinds', error); }
})();
