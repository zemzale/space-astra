# ASTRA

Launch Astra.exe with glfw3.dll and wgpu_native.dll alongside it. Escape exits. On Linux, run `./astra`.
For browser play, run `python -m http.server 8764 --bind 127.0.0.1 --directory web` and open http://127.0.0.1:8764 in WebGPU-enabled Chrome or Edge. Click to capture the mouse. Escape releases it.

## Pause, settings and saves

Press **P** to pause or resume. The browser also pauses when it loses focus or mouse capture. Use the mouse or arrow keys and Enter to adjust sensitivity, toggle camera shake or select a binding. Press a letter or Space to assign it. Assigning a key already in use swaps the two bindings. **P** cancels a pending assignment. Restore Defaults resets controls and effects without erasing progress.

The 21 actions in the menu can be rebound. **P**, number keys for purchases, Ctrl as a second descent key and the left mouse button for gripping stay fixed. The controls below are the defaults.

The game automatically saves completed jobs, sector, credits, upgrades, priority time and banked bonuses. Reopening starts you at a safe sector entry point. Unfinished repairs, the current flight path and the orbital clock restart. Browser saves use local storage on the current site, so the two domains have separate saves. Windows saves to `astra-profile-v1.dat` in the working directory. If saving is unavailable the pause menu shows a warning.

## Six degrees of freedom

Move the mouse to pitch and yaw freely, including over the poles. Hold **Q** to roll left or **E** to roll right. Releasing the key stops the spin and keeps your angle. All three thrust axes follow the suit. You can fly upside down, roll during inspection, and line up a fastener from any reachable angle.

Tap WASD for a short thruster burst, **Space** to rise or **C** to descend. Ctrl also descends. In a browser use C while moving forward because Ctrl+W can close the tab. Hold a key for repeated bursts. Release to coast. Looking around with the mouse leaves your trajectory unchanged. Thrust sideways to bend your path, or turn around and thrust toward the direction you came from to slow down.

Tap **X** to brake along your current trajectory. Hold **X** to stop without reversing. The upper right display shows speed relative to the satellites. The dot shows your drift direction relative to the visor. A hollow dot means you are drifting backward.

Press **F** within five meters to inspect. Press **F** again to exit inspection and abandon the current attempt.

### Local control near a satellite

Within 12 m of an open job the suit switches to local control and brakes your approach for you. The upper right display shows **LOCKED TO AS-xx**. You now move relative to the satellite and are carried along with its drift and tumble.

- **W / S** fly toward or away from where you look.
- **A / D** circle around the satellite and **Space / C** circle over and under it. Your view turns with you, so the hull stays in sight. If you look away from the satellite these keys strafe instead.
- Release the keys to hold position. Movement gets slower and finer near the hull.

Fly past 13 m to return to free flight. The runaway array priority job still spins under you until you match its roll. Local control pauses next to the workshop, and while a tether is attached to another satellite.

Watch for extended solar panels when approaching from the side.

## First-person wrench controls

Approach the exposed side of a fastener within 1.65 meters and hold still (0.55 m/s or less). The reticle turns amber and cyan brackets mark the fastener you can grip. Match the AS number on the optical cover to the objective. Hold the left mouse button or **R** to brace against the satellite. While gripping, horizontal mouse motion or A/D turns the wrench. Release to lift it away.

- **Inspect** the lower hull or aft radiator for an amber ring throwing sparks. Pull left until it clicks and the ring turns cyan. Fly around to the open bay on the front.
- **Repair** the circuit by connecting IN to OUT. Pull left to turn a relay clockwise or right to turn it back. Each full pull is a quarter turn. An incomplete stroke springs back. The coupler does not count toward the turn budget.
- **Watch the surge.** Power creeps in from IN once the board is exposed and turns connected relays amber. The timer shows how long until it reaches a gap. If it does, the breaker trips. You lose the bonus but keep the job. Completing the route sends the charge straight through.
- **Salvage** a wreck by locating its open bay. Aim at the amber clamp and pull right. Release when the white index is inside the highlighted arc. The spring fights back and the arc wanders. If the strain bar fills, the clamp snaps shut. A miss costs the bonus but keeps released clamps.
- **Throw the panels.** Each freed panel floats up beside you. Aim at it and hold the left mouse button or **R** to grab it, face the collector drone, then let go. A longer hold gives a faster throw. The throw nudges you back unless your boots are locked. Panels you ignore drift away after 20 seconds. Press **F** to finish early once all clamps are off.

Relay boards are random and always solvable within the turn budget. Each sector up to the fifth gets harder. Relays burn out, a second output appears, slots bend and gain live wires, and the drone moves faster.

## Suit upgrades

Each completed job pays one credit. Clean work earns one extra credit. For repairs, stay within the turn budget and scrape limit without tripping the breaker. For salvage, release every clamp without a miss. Netting two panels pays one more credit, and netting all three pays two. From the third clean job in a row, each one adds another credit. Abandoning a botched attempt ends the streak. Press **U** to see equipment prices and benefits. Affordable upgrades appear in amber. Press **H** to toggle flight hints. Press the number key in flight to install an upgrade. Installed upgrades are saved automatically.

- **1 / Power wrench / 2 CR** adds a motor with cyan lights. Repairs take half the pull distance. The tool also pre-aligns a relay and widens the salvage window.
- **2 / Thrusters / 3 CR** increases top speed from 8 to 15 m/s with stronger bursts and brakes. Local control is 40 percent faster.
- **3 / Magnetic boots / 2 CR**. Press **B** within 2.6 m to lock to the hull. Press again to leave.
- **4 / Scanner / 2 CR**. Toggle **V** during inspection to locate the active work site through the hull.
- **5 / Floodlight / 2 CR**. Toggle **L** to illuminate the area in front of the visor.
- **6 / Tether / 3 CR**. Press **T** within 35 m of a target. Release thrust to reel in, hold **X** to brake, or press T again to disconnect.
- **7 / Stabilizer / 3 CR**. Toggle **G** to brake automatically when you release thrust in free flight.
- **8 / Tool belt / 4 CR**. The driver opens access panels twice as fast, and the damped grabber steadies cores and cables.

## Field work and dispatch

Two repair jobs per sector need a core replacement. After tightening the coupler, face the open front bay and aim at the ring. Hold the left mouse button or **R** to unscrew the plate. Then hold it on the failed core and move the mouse to guide the core out through the slot. The movement keys also work while holding. The core has mass, so it swings behind your hand and keeps drifting if you let go. Hard knocks against the walls count as scrapes. From sector three, live wires pulse across the slot. Wait for a gap. Guide the new core back in, then grab the loose cable and ease its plug into the socket slowly. Finish by routing the relays.

After the first job in each sector, Control offers one optional priority assignment. Follow the orange SOS ring. Retrieve a recorder with **R** before salvaging the beacon wreck, match a runaway array by holding **M** within 3 m during inspection or using magnetic boots, intercept a drifting hull, or restore power before eclipse. The priority window lasts up to 210 simulation seconds. A missed window leaves the ordinary job available.

Each priority completion banks 3 extra credits. Fly to **BASE** and press **J** within 4 m to dock, collect bonuses and shop. Press **J** to undock. Uncollected bonuses carry between sectors. The wrist display shows credits, completed jobs and a speed bar. Closing speed on the visor is in centimeters per second.

## Orbit

The view starts over Europe just before sunrise. The orbit runs in real time by default. Press O to cycle through 1×, 5×, 20× and 60×. Only the orbital clock changes speed. Look toward the left side of the horizon about 45 seconds into play for the first sunrise. For sunset, turn to look back along the orbit.

The simulation uses a circular orbit at 420 km with a 51.6° inclination. One revolution takes about 93 minutes at 1×, 18 minutes 34 seconds at 5×, 4 minutes 38 seconds at 20×, or 93 seconds at 60×. The planet rotates under the orbital plane, so the ground track changes each revolution. The Sun and starfield are fixed in the inertial frame. The Sun angle and the starting point are chosen for the opening scene. Satellites and suit movement share the same local orbital reference frame.

## Publishing to Cloudflare Pages

ASTRA uses direct uploads. GitHub pushes do not update the live game.
With the build prerequisites below, Node.js and access to the Cloudflare project, run `.\deploy-pages.cmd` from PowerShell in the project folder. This rebuilds locally and publishes the contents of `web/` to production on both [space-astra.pages.dev](https://space-astra.pages.dev/) and [astra.zemzale.com](https://astra.zemzale.com/). Local changes are included even if uncommitted.

## Development

Before building, run `python -m pip install Pillow` and `python prepare_assets.py` from the project directory. The script downloads Earth maps. Existing files are preserved. See [asset credits](web/credits.txt). For Windows, supply the matching GLFW and wgpu-native DLLs separately.

Built with Odin dev-2026-12 and vendor:wgpu. The native build uses wgpu-native v29.0.1.1 shared libraries installed under Odin's vendor/wgpu/lib. Run build.bat for Windows, build.sh for Linux, and build_web.bat or build_web.sh for WebAssembly. Run `odin test . -define:WGPU_SHARED=true` to check progression. On Linux, leave out the define.

On Linux, install GLFW 3 (`sudo apt install libglfw3-dev` on Debian and Ubuntu), clang and a Vulkan driver. Then add two libraries to Odin once per Odin install. This example is for x86-64:

```sh
ODIN_ROOT="$(odin root)"
WGPU=wgpu-linux-x86_64-release
curl -fLO "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/$WGPU.zip"
unzip "$WGPU.zip" -d "$ODIN_ROOT/vendor/wgpu/lib/$WGPU"
"$ODIN_ROOT/vendor/miniaudio/src/build_miniaudio.sh"
```

wgpu-native and miniaudio are linked into the `astra` binary, so running it only needs GLFW and a Vulkan driver.

The platform and GPU setup adapts the Odin examples project (wgpu/glfw-triangle). Browser runtime files come from Odin. The HUD uses triangulated Rajdhani SemiBold glyphs, see Rajdhani-LICENSE.txt.

### Editing Blender models

Both builds embed `eva.mesh`. Edit the wrench and gloves in [eva.blend](models/eva.blend) or the satellite, solar panel, station, repair hardware and suit in [orbital.blend](models/orbital.blend). Save the scene and run its export command, then pack both GLBs and run the tests from the project root. The commands assume Blender and Odin are on your PATH.

```sh
blender -b models/eva.blend --python-exit-code 1 -P models/export_eva.py
blender -b models/orbital.blend --python-exit-code 1 -P models/export_eva.py
odin run tools/pack_eva
odin test . -define:WGPU_SHARED=true
```

The exporter bakes object transforms and modifiers into the matching GLB without saving over your edits. The Odin packer uses `vendor:cgltf` to validate the GLB and write indexed triangles to `eva.mesh`. Rebuild the game to see changes. Keep the blend, GLB and packed mesh together when sharing edits. Running `create_eva.py` or `create_orbital.py` regenerates the source scene and **overwrites manual changes**.

Use unparented mesh objects with UVs and normals. Preserve the editing layout and object prefixes. The wrench and right glove (`Wrench_`, `Grip_`) move together. The `Power_` parts appear only after upgrading. The left palm (`Left_`) and fingertips (`Fingers_`) use separate poses. The exporter offsets both left-hand groups by 0.36 m along X to restore their in-game origin.

Each material slot can use `Alloy`, `Chrome`, `Suit`, `Polymer`, `Ceramic`, `Foil`, `Cell`, `Lens` or `Unlit`, including Blender's numeric suffixes. The renderer uses the material name and base color with its own shaders. Keep the wrench jaw center at 0.376 m along Blender Z for alignment with the service bolts.

### Orbital equipment

Keep each object in its original collection with its name prefix. The collection's `fixture` property gives the Blender layout offset in metres. The exporter subtracts this offset to recover the in-game pivot. A model can have several materials. Meshes must be unparented with normals and a UV map.

- `Bus` contains the body, antenna and drives. `Array` is one detachable segment, repeated at 1.23 m intervals. Its hinge faces local negative X.
- `Hatch`, `Board`, `Bolt`, `Clamp` and `Socket` use local Blender Z as the service axis. Keep the spindle at 0.965 m. Lights, circuit traces, gauges and moving contacts remain under game control.
- `Station` uses the docking target as its origin. The collar faces Blender negative Y.
- `Sleeve` and `Leg` span one metre along Blender Z, centred at the origin. The renderer fits each one between its animated joints. `Boot` and `Watch` follow the ankle and wrist.
