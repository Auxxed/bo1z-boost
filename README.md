# bo1z-boost

**Linux WebGPU performance launcher, native-resolution unlocker, persistent keybind seeder, and local remix mod loader for Black Ops 1 Zombies on [vel.gg/bo1z](https://vel.gg/bo1z).**

## Why Use It (Use Cases)

- **Unlock True WebGPU Performance on Linux** — Launches an isolated Brave/Chromium profile under XWayland (`--ozone-platform=x11`) with Vulkan + WebGPU enabled so rendering runs on Chromium's pipelined WebGPU path instead of falling back to slow main-thread WebGL2.
- **Native 1440p / 4K Rendering** — The bundled `extension/native-res.js` lifts the browser render-target width cap (normally clamped to 1920px) and launches fullscreen kiosk mode so high-DPI monitors render at crisp native resolution.
- **Persistent Keybinds Across Fresh Profiles** — Export your in-game keybinds once (`./bo1z save-binds`) so fresh browser profiles automatically seed your preferred controls via `extension/seed-binds.js`.
- **Local Mod & Shader Remixes** — Drop custom map/script/shader remixes under `remix/<name>/`, compile the bundle automatically via `tools/build-remix.py`, and launch with `--remix <name>`.

## Quick Start (Any Linux Machine)

Requires a Chromium-based browser with Vulkan/WebGPU support (`brave-origin`, `brave`, `brave-browser`, or `chromium`) and Python 3.

```bash
git clone https://github.com/Auxxed/bo1z-boost.git
cd bo1z-boost

./bo1z                        # open map select screen
./bo1z kino                   # launch Kino der Toten directly
./bo1z riese --horde          # launch Der Riese in Hell/Horde mode
./bo1z list                   # list supported maps
./bo1z remixes                # list local remixes
./bo1z kino --remix mymod     # launch with a local remix mod
./bo1z save-binds             # snapshot your current keybinds as defaults
```

### Configuration (Environment Variables)

- `BO1Z_BROWSER` — Path to your Brave/Chromium binary (auto-detects `brave-origin`, `brave`, `brave-browser`, or `chromium` if unset).
- `BO1Z_MONITOR` — Optional Hyprland monitor name to focus before launch (e.g., `BO1Z_MONITOR=DP-2 ./bo1z`).

## Tools & Tests

- `tools/build-remix.py` — Packs `remix/<name>/` assets into `extension/remix-files.js`.
- `tools/ff-scripts.py` & `tools/shaderscan.py` — FastFile script & WGSL shader inspection helpers.

```bash
python3 -B tests/property_check.py
python3 -B tests/verify_invariants.py
```
