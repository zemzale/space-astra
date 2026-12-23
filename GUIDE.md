# ASTRA

Launch Astra.exe with glfw3.dll and wgpu_native.dll alongside it. Escape exits.
For browser play, run `python -m http.server 8764 --bind 127.0.0.1 --directory web` and open http://127.0.0.1:8764 in WebGPU-enabled Chrome or Edge. Click to capture the mouse. Escape releases it.

## Six degrees of freedom

Move the mouse to pitch and yaw freely, including over the poles. Hold **Z** to roll left or **C** to roll right. Releasing the key stops the spin and keeps your angle. All three thrust axes follow the suit. You can fly upside down, roll during inspection, and line up a fastener from any reachable angle.

Tap WASD for a short thruster burst, E to rise or Q to descend. Hold a key for repeated bursts. Release to coast. Looking around with the mouse leaves your trajectory unchanged. Thrust sideways to bend your path, or turn around and thrust toward the direction you came from to slow down.

Tap Shift to brake along your current trajectory. Hold Shift to stop without reversing. The upper right display shows speed relative to the satellites. The dot shows your drift direction relative to the visor. A hollow dot means you are drifting backward.

Tap F within five meters for smaller, more precise bursts. You keep your approach velocity, so start braking before you reach the hull. X exits inspection and abandons the current attempt.

## First-person wrench controls

Approach the exposed side of a fastener within 1.65 meters and slow to 0.55 m/s or less. The center reticle turns amber when you can grip. Hold the left mouse button or Space to brace against the satellite. While gripping, horizontal mouse motion or A/D turns the wrench. Release to lift it away.

- **Inspect** the lower hull or aft radiator for an amber ring throwing sparks. Pull left until it clicks and the ring turns cyan. Fly around to the open bay on the front.
- **Repair** the circuit by connecting IN to OUT. Each full left pull turns a relay clockwise by a quarter turn. Release and grip again to turn it further. An incomplete stroke springs back. The coupler does not count toward the turn budget.
- **Salvage** a wreck by locating its open bay. Aim at the amber clamp and pull right. Release when the white index reaches the highlighted arc. Pull back left if you overshoot. Each success frees a solar panel. A miss costs the bonus but keeps released clamps.

## Suit upgrades

Each completed job pays one credit. Finish within the turn budget or salvage without misses for one extra credit. Press **U** to see equipment prices and benefits. Affordable upgrades appear in amber. Press **H** to toggle flight hints. Press the number key in flight to install an upgrade. It stays active for the session.

- **1 / Power wrench / 2 CR** adds a motor with cyan lights. Repairs take half the pull distance. The tool also pre-aligns a relay and widens the salvage window.
- **2 / Thrusters / 3 CR** increases top speed from 8 to 15 m/s with stronger bursts and brakes. Inspection keeps small directional bursts and gains stronger braking.
- **3 / Magnetic boots / 2 CR**. Press **B** within 2.6 m to lock to the hull. Press again to leave.
- **4 / Scanner / 2 CR**. Toggle **V** during inspection to locate the active work site through the hull.
- **5 / Floodlight / 2 CR**. Toggle **L** to illuminate the area in front of the visor.
- **6 / Tether / 3 CR**. Press **T** within 35 m of a target. Release thrust to reel in, hold Shift to brake, or press T again to disconnect.
- **7 / Stabilizer / 3 CR**. Toggle **G** to brake automatically when you release thrust.
- **8 / Tool belt / 4 CR**. The driver and cable jaws halve the time needed for core and cable work.

## Field work and dispatch

Two repair jobs per sector need a core replacement. After tightening the coupler, face the open front bay and aim at the ring. Hold **R** for each action. Unscrew the plate, extract the failed core, insert its replacement, pick up the loose cable and connect it to the opposite socket. Finish by routing the relays.

After the first job in each sector, Control offers one optional priority assignment. Follow the orange SOS ring. Retrieve a recorder with **R** before salvaging the beacon wreck, match a runaway array by holding **M** within 3 m during inspection or using magnetic boots, intercept a drifting hull, or restore power before eclipse. The priority window lasts up to 210 simulation seconds. A missed window leaves the ordinary job available.

Each priority completion banks 3 extra credits. Fly to **BASE** and press **J** within 4 m to dock, collect bonuses and shop. Press **J** to undock. Bonuses carry between sectors for this session. The wrist display shows credits, completed jobs and a speed bar. Closing speed on the visor is in centimeters per second. Brake early when approaching the arrays.

## Orbit

The view starts over Europe just before sunrise. The orbit runs in real time by default. Press O to cycle through 1×, 5×, 20× and 60×. Only the orbital clock changes speed. Look toward the left side of the horizon about 45 seconds into play for the first sunrise. For sunset, turn to look back along the orbit.

The simulation uses a circular orbit at 420 km with a 51.6° inclination. One revolution takes about 93 minutes at 1×, 18 minutes 34 seconds at 5×, 4 minutes 38 seconds at 20×, or 93 seconds at 60×. The planet rotates under the orbital plane, so the ground track changes each revolution. The Sun and starfield are fixed in the inertial frame. The Sun angle and the starting point are chosen for the opening scene. Satellites and suit movement share the same local orbital reference frame.

## Publishing to Cloudflare Pages

ASTRA uses direct uploads. GitHub pushes do not update the live game.
With the build prerequisites below, Node.js and access to the Cloudflare project, run `.\deploy-pages.cmd` from PowerShell in the project folder. This rebuilds locally and publishes the contents of `web/` to production on both [space-astra.pages.dev](https://space-astra.pages.dev/) and [astra.zemzale.com](https://astra.zemzale.com/). Local changes are included even if uncommitted.

## Development

Before building, run `python -m pip install Pillow` and `python prepare_assets.py` from the project directory. The script downloads Earth maps. Existing files are preserved. See [asset credits](web/credits.txt). For Windows, supply the matching GLFW and wgpu-native DLLs separately.

Built with Odin dev-2026-12 and vendor:wgpu. The native build uses wgpu-native v29.0.1.1 shared libraries installed under Odin's vendor/wgpu/lib. Run build.bat for Windows and build_web.bat for WebAssembly. Run `odin test . -define:WGPU_SHARED=true` to check progression.

The platform and GPU setup adapts the Odin examples project (wgpu/glfw-triangle). Browser runtime files come from Odin. The HUD uses triangulated Rajdhani SemiBold glyphs, see Rajdhani-LICENSE.txt.
