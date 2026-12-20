# Sandstorm

Post-apocalyptic 3D arcade vehicle-combat game (Mad Max meets steampunk and cyberpunk), built with **Godot 4**.

- Game design: [`docs/gdd.md`](docs/gdd.md)
- Art style: [`docs/art-style.md`](docs/art-style.md)
- Lore, factions and towns: [`docs/lore.md`](docs/lore.md)
- Engine comparison: [`docs/engine-comparison.md`](docs/engine-comparison.md)
- Current prototype and how to run it: [`docs/prototype.md`](docs/prototype.md)
- Mission 1 build notes and balance values: [`docs/mission1.md`](docs/mission1.md)
- Mission 2 (water tanker) build notes: [`docs/mission2.md`](docs/mission2.md)
- Mission 3 (sandstorm) build notes: [`docs/mission3.md`](docs/mission3.md)
- Heat (harder laps, built) and the next-road proposal "Breaking Gearjaw": [`docs/endgame.md`](docs/endgame.md)
- Mission 4 "Breaking Gearjaw" (side road from Cinder Cross, boss Old Mother): [`docs/gearjaw.md`](docs/gearjaw.md)
- Zone 2 (open map, the Spillway, Holdfast Dam, the Slag Run, Rustcradle, the Glass Road, Lumen Vault, Chrome Scar, the Boilerback, zone 2 Heat, the return roads): [`docs/zone2.md`](docs/zone2.md)
- Sound and music (CC0, where each file comes from): [`audio/SOURCES.md`](audio/SOURCES.md), mix in `scripts/sfx.gd`
- Android APK builds (GitHub Actions, prereleases, signing): [`docs/android-build.md`](docs/android-build.md)
- **To do:** set up the Android signing key so updates install: [`docs/signing-key-setup.md`](docs/signing-key-setup.md)

## Quick start
Open `project.godot` in Godot 4.4 and press F5. The start menu has 3 save slots: *New game* in an empty slot starts in Cinder Cross, *Play* loads a slot, *Continue* picks up the slot you played last. Upgrades are in each town's *Workshop* tab.

The mission autopilots take `UPGRADES=max` to test with a fully upgraded car.

Tests (headless):
```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 -s tools/smoke_test.gd     # driving, touch joystick, weapons
godot --headless --path . -s tools/trade_test.gd                    # trading and saved progress
godot --headless --path . -s tools/boilerback_test.gd               # the Boilerback deal in Rustcradle's workshop
godot --headless --path . -s tools/save_slots_test.gd               # save slots and the start menu
godot --headless --path . -s tools/graphics_test.gd                 # graphics levels: applied, saved, menu button
godot --headless --path . --fixed-fps 60 -s tools/pause_test.gd     # pause menu in a mission road
godot --headless --path . -s tools/jobs_test.gd                     # job boards: posting, paying, saving, JOBS tab
godot --headless --path . -s tools/orders_test.gd                   # orders from the west: posting, a fetch trip, handing over, JOBS tab
godot --headless --path . -s tools/camera_wall_test.gd             # camera behind the buildings: see-through around the car
godot --headless --path . -s tools/town_test.gd                     # town screen buttons (armour bar, cargo racks, special weapons)
godot --headless --path . --fixed-fps 60 -s tools/mission_test.gd   # Mission 1 autopilot
godot --headless --path . --fixed-fps 60 -s tools/tanker_test.gd    # Mission 2 autopilot
godot --headless --path . --fixed-fps 60 -s tools/storm_test.gd     # Mission 3 autopilot
godot --headless --path . --fixed-fps 60 -s tools/gearjaw_test.gd   # Mission 4 autopilot (UPGRADES=max SPECIAL=rockets)
godot --headless --path . --fixed-fps 60 -s tools/spillway_test.gd  # Zone 2: the Spillway autopilot (UPGRADES=max by default)
godot --headless --path . --fixed-fps 60 -s tools/slag_run_test.gd  # Zone 2: the Slag Run autopilot (UPGRADES=max by default)
godot --headless --path . --fixed-fps 60 -s tools/road_home_test.gd # The Road Home: Holdfast Dam to Cinder Cross, Hinge in the Tender (UPGRADES=start by default, GRUDGE=<n> for Hinge's grudge 0-3)
godot --headless --path . --fixed-fps 60 -s tools/glass_road_test.gd  # Zone 2: the Glass Road autopilot (UPGRADES=max by default)
godot --headless --path . --fixed-fps 60 -s tools/chrome_scar_test.gd  # Zone 2: Chrome Scar autopilot (UPGRADES=max by default, GUN=<n>)
# The zone 2 autopilots take CAR=boilerback (with UPGRADES=start: the Boilerback as Gristle hands it over)
# and HEAT=<n> for zone 2 Heat 0-3; BACK=1 drives the return road on slag_run_test.gd (the Smelter's Grudge), chrome_scar_test.gd (the Custody Run) and glass_road_test.gd (the Lockdown)
```

## App icon

The icon (`icon/`) is the fully upgraded Boilerback head-on, rendered from the game's own car model, on a dusk-desert backdrop. Regenerate it after changing the car's look:

```bash
xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 1024x1024 -s tools/render_icon.gd -- /tmp/front.png
python3 tools/make_icon.py /tmp/front.png   # needs Pillow
```

It writes `icon.png` (project icon), `icon_192.png` (Android launcher) and the Android adaptive layers `icon_foreground.png` / `icon_background.png`, which `export_presets.cfg` points to.

## Market backdrops and trader portraits

Each town screen shows its market (`art/markets/<town>.jpg`) and its trader's portrait (`art/portraits/<town>.jpg`), rendered from the game's own low-poly pieces (see `docs/art-style.md`). Re-render after changing them (the portraits use the market pictures as their backdrop, so markets first):

```bash
xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 1920x1080 -s tools/render_markets.gd   # or -- <town id> ...
xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 640x480 -s tools/render_portraits.gd   # or -- <town id> ...
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 1920x1080 res://tools/render_menu.tscn   # title picture
godot --headless --path . -s tools/render_clouds.gd   # cloud layer of the mission skies
godot --headless --path . --import
```

## Road and ground

The road surfaces and the open ground are painted by shaders (`shaders/road.gdshader`, `shaders/ground.gdshader`; see `docs/art-style.md`). To check them, take one screenshot per road section (`CLOSE=1` looks down from close above):

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 1280x720 -s tools/render_roads.gd -- /tmp/roads [mission ...]
```

## Enemy vehicles

The enemy vehicles and the water tanker are built from the shared parts in `scripts/enemy_kit.gd` (see `docs/art-style.md`). To check them, take a front and a back picture of each:

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_enemies.tscn -- /tmp/enemies [bike buggy siphon cutter escort cargo rig mother tanker ghost wasp sentinel]
```

The Spillway's flood wave (front, side, from above, and caught in it):

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_flood.tscn -- /tmp/flood
```

Every mission road with the game's lighting and colour grading (the chase view and a view from above):

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x540 res://tools/render_missions.tscn -- /tmp/missions
```

The render tools (and tests) always run at High graphics and never touch the saved level.
To render another level, set `GFX=low` or `GFX=medium`, e.g.
`GFX=low xvfb-run -a godot ... res://tools/render_missions.tscn -- /tmp/low mission1`.
