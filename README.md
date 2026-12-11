# bo1z-boost

> [!WARNING]
> **Archived — no longer works.** `vel.gg/bo1z` was taken down following an Activision DMCA notice ([Lumen #100105603](https://lumendatabase.org/notices/100105603), HTTP 451). Because bo1z-boost only launches that site, the launcher no longer works out of the box. This repository is kept archived as a read-only reference for the Linux WebGPU/Vulkan launch flags, local fastfile/D3D9 shader tools (`tools/ff-scripts.py`, `tools/shaderscan.py`), and Hypothesis/Z3 verification tests.

A Linux launcher for Black Ops 1 Zombies on [vel.gg/bo1z](https://vel.gg/bo1z).

This is an unofficial tool. The game stays on vel.gg. bo1z-boost only opens that site in its own Brave or Chromium window, with WebGPU on, and a small extension for native resolution, saved keybinds, and local remix mods. If vel.gg changes or goes down, this has nothing to launch.

## Try it

You need Linux, Python 3, and a Chromium browser that can do Vulkan and WebGPU. The script looks for `brave-origin`, `brave`, `brave-browser`, then `chromium`.

```bash
git clone https://github.com/Auxxed/bo1z-boost.git
cd bo1z-boost
./bo1z
```

That opens the map select. The first run downloads the game pack into `~/.local/share/bo1z-brave`. That profile is separate from your normal browser, so the flags stick even when Brave is already open.

```bash
./bo1z kino                   # Kino der Toten
./bo1z riese --horde          # Der Riese, Hell mode
./bo1z list                   # map names
./bo1z remixes                # folders under remix/
./bo1z kino --remix hello     # Kino with the bundled hello remix
./bo1z save-binds             # keep your current keybinds for the next fresh profile
```

Map names: `five`, `kino`, `riese`, `nacht`, `verruckt`, `shinonuma`, `ascension`, `cotd`, `shangrila`, `moon`. A full vel.gg URL works too.

`--horde` turns on Hell mode for `five`, `kino`, `riese`, `nacht`, `verruckt`, and `shinonuma`.

If the browser is somewhere unusual:

```bash
BO1Z_BROWSER=/path/to/brave ./bo1z
```

On Hyprland, new windows open on the focused monitor, so the launcher focuses one first. The default name is `DP-3`. For another screen:

```bash
BO1Z_MONITOR=DP-2 ./bo1z
```

## What it actually changes

The site has a slow path (WebGL2 on the main thread) and a faster one (WebGPU on its own thread). Chromium will only bring up Vulkan, which WebGPU needs on Linux, under X11. The launcher forces that with `--ozone-platform=x11` and runs the window fullscreen, in kiosk mode, so the game sizes itself to the monitor.

The extension in `extension/` loads on `https://vel.gg/bo1z/*` and does three jobs:

- `native-res.js` stops the page from clamping the game canvas to 1920 pixels wide, and uses the window size instead. That is how a 1440p or 4K monitor renders at its real pixel size.
- `seed-binds.js` writes the binds saved by `./bo1z save-binds` into a fresh profile. Change your keys in game, run `./bo1z save-binds`, and the next new profile starts with those.
- `remix.js` loads a mod from `remix/<name>/`. Every launch runs `tools/build-remix.py`, which packs those files into `extension/remix-files.js`. Edit a script, launch again, and the mod is updated.

`remix/hello`, `remix/hub`, and `remix/gungame` are small examples you can start from.

## Extra tools

These are for poking at the game files while writing a remix. They are not required to play.

- `tools/ff-scripts.py` pulls scripts and other raw text out of a Black Ops 1 fastfile.
- `tools/shaderscan.py` scans a fastfile for D3D9 shader bytecode.

```bash
python3 -B tests/property_check.py
python3 -B tests/verify_invariants.py
```

## License

[MIT](LICENSE). Copyright (c) 2026 Nicholas Cushman.
