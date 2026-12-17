# Art Style Guide

_Created 2026-12-03. Record every visual decision here._

## Decisions
| Topic | Decision |
|---|---|
| Style | **Stylised low-poly** (decided 2026-12-03) |
| Engine | Godot 4 |

## Visual pillars
1. **Rust and dust:** worn, patched, hand-made. Nothing looks factory-new.
2. **Brass and steam:** pipes, gauges, rivets, puffs of steam on old-world machines.
3. **Neon in the ruins:** rare, bright cyberpunk accents.

## Palette
| Role | Colour |
|---|---|
| Sand | `#C9A66B` |
| Rust | `#8B4513` |
| Dark oil | `#2B2420` |
| Dusty sky | `#D8B48A` |
| Brass | `#B5A642` |
| Copper | `#B87333` |
| Neon magenta (accent, < 10% of screen) | `#FF2E88` |
| Neon cyan (accent, < 10% of screen) | `#00E5FF` |

Day is hot and washed out. Night is dark, lit by neon and fire.
In code, the palette lives in `scripts/art.gd`.

## 3D guidelines
- Chunky, readable shapes. Vehicles must be recognisable by silhouette alone.
- Budgets: hero vehicle ≤ ~10k triangles, props ≤ ~2k. Reuse modular kits.
- Faction cues:
  - **Rustborn:** spikes, rust, red paint
  - **Brass Covenant:** brass, boilers, clean engineering
  - **Neon Remnant:** dark chrome, neon trim
  - **Ghost Drones:** sun-yellowed white plastic, one glowing eye

## UI
- Riveted metal panels with neon readouts.
- XMR symbol: a stylised coin, never a copy of the official Monero logo.
- Touch targets at least 48 px. High-contrast text that's readable in sunlight.

## Prototype placeholders (2026-12-03)
The prototype uses code-built primitive meshes in palette colours:
- Rustborn raider bike: red paint, rust, front spikes
- Brass Covenant water tower; a dead Neon Remnant sign (the only magenta neon)

## Player buggy (code-built, 2026-12-04)
`scripts/car_visuals.gd`. Low-poly, made of primitives in the palette colours.

- **Silhouette:** rusty tub with a wedge bonnet, open roll cage with the driver (helmet, brass goggles), riveted brass ram with rust spikes, warm headlights, two brass exhaust stacks, a spare wheel on the back, the auto-gun turret on the cage, a thin cyan underglow (the only neon).
- **Movement:** the body sits on a spring. It pitches when accelerating or braking, rolls out of turns and bounces on landings. The wheels spin (with visible spokes) and the front wheels steer.
- **Effects:** sand dust behind the rear wheels; steam puffs from the stacks (more on boost); a cyan neon flame from the stacks while boosting; dark smoke below 40% armour, sparks below 20%.
- **Upgrades show on the car:**

| Upgrade | Level 1 | Level 2 | Level 3 |
|---|---|---|---|
| Armour | riveted side plates | bonnet plate | brass spikes on the sides |
| Engine | extra copper stacks | more stacks | supercharger on the bonnet |
| Auto-gun | muzzle brake | twin barrel | ammo drum and cyan sight |
| Special weapon (steam) | copper boiler behind the seat (grows per level) | bigger | glowing magenta gauge |
| Special weapon (rockets) | rocket pod with four tubes on the roll cage | extra brass band | magenta neon strip |
| Cargo racks | brass frame over the bed (5th crate) | 6th crate | — |

Budget check: well under 10k triangles (mostly boxes and 6–10-sided cylinders). A real model (`.glb`) can replace the parts later and keep the animation (see the generation prompt in the chat notes / GDD).

## Roadside: buildings and ruins (built 2026-12-10)

The track's side walls are invisible collision boxes. What you see is `WallDressing` (scripts/wall_dressing.gd), generated per section from its `wall_height` and `wall_color`:

- **Tall walls (5 m and up): a row of buildings** standing on the road edge, 0.75–1.45× the wall height and 7–14 m deep. Some are split in two, some have a collapsed top, and roofs carry water tanks, machine rooms or antenna masts. Now and then a neon sign faces the road.
- **Low walls: ruins.** A low base course runs along the whole edge, with broken chunks of different heights on top, some leaning, with jagged steps. Rubble lies at the foot, and now and then a pillar with rebar sticks up. Behind ruins of 2.5 m and up, there is sometimes a burnt-out building shell.
- **One shader paints them all** (shaders/building.gdshader): window bays (dark, boarded up, or a few lit amber), floor bands, shop fronts with shutters at street level, and grime at the foot. It needs no textures: each building is one box in a MultiMesh per section.
- **See-through around the car:** the chase camera sends the car's position to the shader every frame (the global shader parameter `occlusion_target`). Any building or ruin between the camera and the car is dithered away in a cone around the line of sight, so the car stays visible when the camera ends up behind a wall on a bend. `tools/camera_wall_test.gd` sets this up.

## Market backdrops (built 2026-12-12)
Each town screen shows its market behind the panels: `art/markets/<town>.jpg` (1920×1080), rendered by `tools/render_markets.gd` from the game's own low-poly primitives, so they match the roads. `scripts/town.gd` lays it under a dark gradient (darkest behind the header and at the bottom); the header text has a dark outline, and the panels are 80% opaque. A town without a picture keeps its plain colour.

| Town | Time of day | What's in it (lore cues) |
|---|---|---|
| Cinder Cross | Late afternoon, warm dust | Patched-awning stalls, Ma Tallow's jerky racks, bulb strings, fire barrels, the crossroads signpost (Sump City, Static Mile, Gearjaw), a dead water tower and a wind pump |
| Sump City | Hazy noon | Brass Covenant pump houses: brick and brass, copper boilers, gauges, steam, big pipes over the street, the guild water tower, "BY VALVE AND GAUGE" banners, water barrels |
| Static Mile | Night | Dark chrome towers with magenta/cyan neon edges, vertical signs (CHIPS, SIGNAL, LOAN, 24/7), cables, neon kiosks, a holo board ("complimentary neon") |
| Holdfast Dam | Cold morning | The stained dam wall across the view: brass penstocks, sluices pouring, gauge towers; covenant stalls, cranes and valve stacks at its foot |
| Rustcradle | Red dusk | Walls of stacked wrecks, the clan forge glowing, smoke, fire barrels, clan banners ("NEVER WASTE A BOLT"), the spiked gate, the Smelter parked down the street |
| Lumen Vault | Blue dusk | The Vault door with magenta neon edges, the holo board ("THE BOARD IS IN SESSION"), cooling towers with cyan rings, chrome lamp posts, coolant canisters, the liaison's holo kiosk |

Rules: keep the interesting parts in the top third and at the edges (the panels cover the middle); no big town-name signs mid-picture (the screen already has the name); light dust fog only (0.0025–0.008), or the scenes wash out to one colour. Re-render: `xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 1920x1080 -s tools/render_markets.gd -- [town ...]`, then `godot --headless --path . --import`.

## Trader portraits (built 2026-12-12)
Each trader panel on the town screen shows a portrait: `art/portraits/<town>.jpg` (640×480), rendered by `tools/render_portraits.gd`. Low-poly busts from the game's own primitives (chunky box heads, pixel eyes and brows, block noses), head and shoulders, lit like their town (a key light plus a coloured rim), with the town's market picture behind them, darkened. In the panel the picture sits in a 2 px frame in the town's accent colour. A town without one keeps the old silhouette.

| Trader | Look (lore cues) | Light |
|---|---|---|
| Ma Tallow, Cinder Cross | Old jerky trader: grey bun, brass earring, apron, a string of jerky over her shoulder, the ledger she never shows anyone | Warm fire light |
| Clerk Ordway, Sump City | Guild quartermaster who weighs everything twice: high-collared green coat, brass buttons, a gauge badge, a brass monocle on a chain, neat parted hair | Hazy noon, brass rim |
| Vex-9, Static Mile | Smiling chip broker: the glowing cyan jaw implant, spiky pale hair with one magenta spike, dark chrome jacket with neon trim | Violet key, magenta rim |
| Warden Pell, Holdfast Dam | Broad sluice warden: oilskin coat and collar, grey beard, a brimmed hat with a brass band, the great sluice key over his shoulder | Cold morning, warm rim |
| Gristle, Rustcradle | Clan mechanic: shaved head, soot, welding goggles pushed up, mutton chops, scorched leather vest, a big spanner | Forge orange |
| Liaison Oriel, Lumen Vault | The board never comes in person: a cyan hologram of a sleek executive, scan lines, a flicker, glowing eyes | Cyan |

Rules: no shadows from the key light (a box nose casts a "bruise"); no blocky hands (they read as floating boxes); keep the head large in frame, since the panel shows it at about 200×160 px.

## Hits and wrecks

Impact effects are built in code by `scripts/fx.gd` (`Fx`). They're one-shot CPU particles and tweened meshes that free themselves, with at most ~40 alive at once.

- **Sparks:** short, hot chips (white-yellow → orange → gone) that stretch along their flight.
  - Gun hits get a small burst, at most every 0.12 s per enemy.
  - Rams get a big burst at the contact point, sized by the ram speed.
  - Hub blades and hits on the player's car get a medium one.
  - Old Mother's shield sparks too.
- **Wrecks:** every enemy that goes down gets the same sequence:
  - a light flash;
  - a two-layer fireball (white-hot core, orange shell, burning out to red);
  - flying embers and a column of dark smoke;
  - a soot scorch on the ground, which fades after ~14 s, with at most 12 kept.
  - The size follows max health (bikes ~0.7, rigs up to 2.6), or the enemy's `explosion_size` if set.
- **Player wreck:** a bigger fireball, then the car keeps smoking (`Fx.burning`).

## Road and ground (built 2026-12-13)

Both are painted by shaders with no textures, in the same way as the buildings. Detail fades with distance, so far away only the broad patches remain and nothing shimmers. Bumps come from screen-space derivatives (`bump_normal` in `shaders/surface_noise.gdshaderinc`), so the meshes need no tangents.

**The road** (`shaders/road.gdshader`) has one material per track section. `Track` gives the mesh UVs in metres: across the road from the centre line, and along it. Every surface gets worn wheel tracks (a few pairs that wander and fade in and out), broad tone patches, and sand blown in from the verges in lumpy drifts, with now and then a patch of sand out on the road. The sand takes the ground's colour from the global shader parameter `ground_tint`.

Each section picks a `"surface"`. Without one, a striped highway is asphalt and everything else is packed dirt.

| Surface | What it shows | Used on |
|---|---|---|
| `asphalt` | Sun-bleached grey, dark tyre tracks, crack networks and a centre crack, darker repair patches, potholes with gravel and a crumbled rim, glossy oil stains, a crumbling edge | Highways, Chrome Scar, the storm's corporate ruins, Gearjaw's fortress |
| `dirt` | Ruts, washboard ripples, pebbles, dried and cracked crust off the tracks | Most country roads |
| `salt` | White polygon ridges, grey tracks | The salt flats |
| `glass` | Fused sheets with bright seams, tiny shards tilted at random so the sun glints off different ones as you drive | The Glass Road's plain and relay field |
| `slag` | Black cinder plates, polished grey tracks, a few embers still glowing | The Slag Run's slag field and vents |
| `mud` | Damp dark ground, puddles that mirror the sky, water in the ruts, dried cracked mud where it's high | The Spillway's drowned town and mudflats |

`"drift"` sets how much sand blows in (default 1).

**The ground** (`shaders/ground.gdshader`) is set up by `World.add_ground(parent, center, extent, style, color)`. Use `World.set_ground(parent, color, style, roughness)` to repaint it later; this also sets `ground_tint`.

| Style | What it shows | Used on |
|---|---|---|
| `sand` | Big pale and dark patches, wind ripples where the sand is loose, gravel pans, dry scrub, rare rocks | Zone 1 (default) |
| `rubble` | Cracked concrete slabs, debris chunks, dust | Chrome Scar |
| `glass` | Fused sheets, seams, glittering shards | The Glass Road |
| `slag` | Black crust plates, cold flows, rare embers | The Slag Run |
| `silt` | Sand with dried mud plates and damp hollows | The Spillway |

Check them with `tools/render_roads.gd`. It takes one picture per road section from the chase camera, or from close above with `CLOSE=1`. The Android build uses the mobile renderer, so judge colours with it (Vulkan; lavapipe works in a container):

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 1280x720 -s tools/render_roads.gd -- /tmp/roads [mission ...]
```

## Enemy vehicles (built 2026-12-13)

The Rustborn and clan vehicles, the two bosses and the water tanker are built from shared parts in `scripts/enemy_kit.gd` (`EnemyKit`). Their collision boxes didn't change, so gameplay is the same.

Each vehicle owns a `VehicleLook` (`scripts/vehicle_look.gd`). It holds the shared materials, the spinning wheels, dust, exhaust and damage smoke, and does the mesh merging. `Enemy` owns one, and so does the `WaterTanker`, which isn't an enemy.

- **Shared parts:**
  - spoked wheels with tread lugs, which spin with the vehicle's speed;
  - riders with spiked shoulder pads, a helmet, brass goggles, a dust scarf and a red mohawk;
  - spikes, skull trophies, caged headlamps, riveted plates and rag banners on poles;
  - exhausts that puff smoke, and dust behind the rear wheels when moving.
- **Materials:** they come from `Enemy.kit_mat` (`VehicleLook.mat`), shared per vehicle and made by the vehicle's own material factory, so the whole vehicle darkens when it's wrecked. Hits don't flash the body any more (the auto-gun hits ~8 times a second, so it strobed). The gun's beam, the sparks and the health bar show the hits instead (see "Auto-gun beam").
- **Damage smoke:** bigger vehicles trail dark smoke below 40% health (`add_damage_smoke`).
- **Draw calls:** at the end of its build, each enemy calls `merge_look()`. This merges its static parts into one mesh per material, and each wheel's parts into its spinning node, so an enemy is about 25–55 draw calls instead of 80–150. Moving parts, such as the truck turret, are passed in `keep`.

| Enemy | Look |
|---|---|
| Raider bike (Rustborn) | Red tank, copper engine and fork, a skull and spikes on the front, spiked bars, twin pipes, a rag banner, the rider leaning in |
| Clan buggy (Rustcradle) | Orange tub, sloped bonnet with a grille, a spiked push bar with a skull, roll cage, engine and stacks out the back, fat rear tyres, a spare, a clan banner |
| Siphon raider | Red buggy with a strapped siphon drum, the hose coiled on it, a pump with a brass gauge, a big ram spike |
| Clan cutter | The same buggy in clan orange: three gas bottles with brass valves, a torch arm over the cab with a glowing nozzle and sparks, the driver's welding mask |
| Escort truck | Red armoured cab (plates over the windscreen with a slit), grille, caged lamps, a spiked bumper with a skull, stacks, a plated bed with barrels and a crate, side spikes, the turret |
| Cargo truck | The same cab; the stolen brass pump chained down on the flatbed, with flanges, pipes and a gauge |
| The Smelter (war rig, Slag Run) | Hinge's old red cab with a clan-orange stripe and side armour, a hot windscreen slit, grille, an iron plough with spikes and a skull, the crucible in a brass cradle with glowing slag (also in the pouring lip), painted plough blades with spikes, soot-mouthed stacks, clan banners. The side lamps still flash before a swing |
| Old Mother (Gearjaw's locomotive) | Riveted copper boiler with brass bands, a steam dome and whistle, a flared stack, the great skull with horns and magenta eyes on the smokebox, a brass cowcatcher, railings on the running boards, a cab with lit windows and a ladder, two banners, red-rimmed drive wheels with coupling rods. Vents, brake lights, the boiler glow and the shield work as before |
| Water tanker (Brass Covenant) | Clean engineering, no spikes: a riveted copper cab with a guild-green band, portholes, a brass grille, round lamps and the guild's gauge badge; a brass tank with copper rings, rivets and domed ends, a hatch with a valve wheel, a railed catwalk, a ladder, outlet valves, the blue sight gauge in a brass frame, brass-rimmed wheels, white steam from the stack, a green pennant |
| Ghost Drone (Neon Remnant) | A sun-yellowed white saucer with a dirty belly, panel seams, copper and teal livery rings and a stencilled "PROPERTY" number. It has a sensor dome, an antenna with a blinking red beacon, the kit eye (lens, bezel and a glowing pupil), four ducted rotors on booms that spin unmerged, a charge bay with hazard rings, and skids |
| Wasp (swarm drone) | The same yellowed plastic as a wasp: a thorax and an abdomen with dark and copper stripes, a tail sting, four small ducted rotors, the red kit eye (it still flashes before the dive), and zap prongs under the nose that crackle blue while it warns and dives |
| Sentinel (Neon Remnant escort car) | A low wedge of dark polished chrome over a gunmetal chassis. It has a splitter with a cyan light bar, cyan slit lamps and chevron, a louvred hood vent, fenders, magenta neon on the sills and shoulders, a smoked canopy with a magenta visor strip, and a sensor dome. At the back sit a winged spoiler with a magenta edge, red tail slits, and the arc emitter in a chrome ring with fins, which still charges up before each burst. The slick wheels have chrome rims and glowing cyan hubs |

Check them with `tools/render_enemies.tscn`. It parks each enemy on sand and shoots it from the front and the back:

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_enemies.tscn -- /tmp/enemies [bike buggy siphon cutter escort cargo rig mother tanker ghost wasp sentinel]
```

Every enemy vehicle is now redone. The Remnant's strongbox hauler keeps its chrome look.

## Mission skies (built 2026-12-12)

Every road's sky is drawn by `shaders/desert_sky.gdshader`, set up in `World.add_environment`:
- **Gradient:** from the top colour down to the horizon colour.
- **Sun:** a soft disc with a wide glow.
- **Clouds:** a baked cloud layer, `art/sky/clouds.png`, made by `tools/render_clouds.gd`. It has long thin streaks low over the horizon and soft banks higher up.
- **Far country:** three layers of silhouettes, far to near, each one darker and less hazy.

Missions change the colours with `World.set_sky_colors(sky, top, horizon, ground_bottom)`.

The silhouettes come from `Horizon`, a node every mission adds:
- It bakes a 4096×1 height profile into the shader, with a few lit windows or beacons on the near layer.
- Its style follows the region:
  - `mesas`: flat-topped buttes, the default for Zone 1;
  - `ruins`: a dead corporate skyline with magenta and amber windows (Chrome Scar);
  - `spires`: leaning glass shards and relay masts with cyan beacons (Glass Road);
  - `stacks`: smelter chimneys over slag mesas (Slag Run).
- Set `horizon.style` in `_build_level`.
- The ink is the ground colour cooled by the sky and kept clearly darker than the horizon, so pale roads still show it.

Dust and smoke:
- The sky takes only 15% of the depth fog on a clear day.
- When a mission thickens the fog past 0.009 (a sandstorm closing in, smoke, the flood), the silhouettes and then the whole sky fade into the dust. They are fully gone at 0.02.

## Title picture (built 2026-12-12, redone 2026-12-13)

The main menu shows `art/menu/title.jpg` (1920×1080). It is rendered by `tools/render_menu.tscn`, a scene because the car and the enemies need the autoloads, with the game's own mobile renderer (Vulkan).

The scene uses the game's own pieces:
- **The Boilerback:** upgraded, with its lamps lit and its neon underglow. Its turret has swung round and the auto-gun beam is on the bike behind it.
- **The chase:** two Rustborn raiders down the road behind it, a raider bike close and a clan buggy further back. Each of the three kicks up a dust trail.
- **Road and ground:** the old road drawn by the road shader (worn wheel paths, cracks, sand blown in), on sand drawn by the ground shader. The dunes use the same material.
- **The sandstorm:** a front rolling in on the left, built from lumpy spheres with `shaders/dust_cloud.gdshader`. Their edges thin out, so overlapping spheres read as billows rather than rocks, and the low sun glows through the thin edges. The front sits 150–350 m out: any further, or with the haze's sun glow on (`fog_sun_scatter`), and the haze bleaches it pale.
- **Lighting:** the mission sky at dusk with mesas on the horizon, and the dusk grade (`World.grade(env, true)`).
- **Distance:** a rust town's stacks and neon down the road, and a leaning sign: "CINDER CROSS 12".

`scripts/menu.gd` lays a gradient over it: darker down the middle column and at the top and bottom. The title has a dark outline. The save-slot panels cover most of the middle, so the picture mostly shows round them: the sky and the storm top left, the car on the right.

## Molten slag (Slag Run, built 2026-12-13)

Slag pools, lakes and dropped slag are drawn by `shaders/molten_slag.gdshader`:
- Plates of dark crust drift on glowing melt, with bright cracks between them. The melt is white-hot where it wells up and pulses slowly.
- The pattern is in world space, so no two pools look alike.
- A `heat` parameter takes it from molten (1) to cold (0). Dropped slag cools off this way, and the cold slag flows beside the road sit at 0.1–0.25, where only a few cracks still glow.

The pool's shape and dressing come from `SlagPool`:
- **Shape:** a ragged superellipse slightly larger than the burning rectangle, so what you see covers where it hurts.
- **Shore:** the crust thickens towards a shore of black slag lumps.
- **Hot pools only:** embers rising and a flickering orange light, which fades out beyond ~100 m.
- **Decor:** `decor = true` makes a pool harmless, for the lakes beyond the walls.

The mission ground:
- The Slag Run's ground is near-black with almost no specular.
- The mission switches off sky reflections, so the ground stops catching the haze and reading as pale sand.
- The sun is dull through the smoke, so the slag does the lighting.
- Sparks and ash drift round the camera for the whole run.

Slag geysers (`SlagGeyser`):
- **Asleep:** a crusted cone with a pool of melt in its mouth (the slag shader at low heat), with glowing cracks running out to the eruption radius.
- **Warning:** the melt heats up, the cracks and the reach ring flicker brighter and brighter, bubbles pop and the vent starts to glow.
- **Eruption:** a tapering column from `shaders/slag_spout.gdshader`, with streaks rushing up, a white-hot core, crust tearing off and a ragged top.
  - It shoots up, wobbles, then sinks back into the mouth.
  - Blobs rain from the top, sparks burst at the start and an orange flash lights the area.
  - A smoke puff follows once it's over.

## Flood water (Spillway, built 2026-12-13)

The Spillway's flood is drawn by `shaders/flood_water.gdshader`. The old wave was three see-through boxes; it is now one mesh built by `MissionSpillway._wave_mesh` from a side profile:
- **Shape:** a steep face, 13 m high, rises from a toe 8–9 m behind the flood front to a curling crest. The flood water behind it stretches 250 m back up the riverbed. The wave is 260 m wide and sinks to a quarter of its height over the last 50 m at each end.
- **Movement:** along its width the wave rises and sags, and the front bulges ahead or lags behind, so its top edge isn't a straight line. Swells roll over the water behind.
- **Water:** dark grey-green with brown silt swirls. It is fairly rough, so it doesn't mirror the pale desert sky and read as sand.
- **Foam:**
  - a ragged white band on the crest;
  - foam streaks pouring down the face;
  - white water churning at the toe;
  - foam rafts and flow lines drifting on the water behind.
  
  The pattern flows towards the front, so the water seems to rush over the crest.
- **The lip:** its underside is darker, in its own shadow.
- **On top:** wreckage rides the crest and tumbles over it: planks, barrels, a door, tyres and a fence panel. Fine spray flies off the crest.
- **Caught:** while the water has you, the wave is hidden, as before, so the camera isn't inside it. A torrent surface, the same shader, then runs round the car at wheel height. Its pattern is fixed to the riverbed and flows on top of that. The fog in the water is lighter than before (0.03), so you can see the torrent.

The chase camera sits 9 m behind the car and the wave's face 8 m behind the front, so on a straight road you mostly see the wave on curves and when it catches you. Check it with `tools/render_flood.tscn`. It parks the wave on the gorge road and saves `front.png`, `side.png`, `high.png` and `caught.png`:

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_flood.tscn -- /tmp/flood
```

## Lighting and colour grading (built 2026-12-13)

Every road's light comes from `World.add_environment`. Its grading is set by `World.grade(env, dusk)`. Before this, the haze, the bright sky light in the shade and the Filmic tone mapper turned every scene sepia: the buildings, the foam and the sand all came out the same beige.

Daylight (the default):
- **Sun:** warmer and a little stronger (`SUN_COLOR`, `SUN_ENERGY` 1.55).
- **Shade:** the sky's light mixed about half and half with a cool blue (`AMBIENT_COOL`), so shadows read as shade, not as darker sand.
- **Tone mapping:** ACES at exposure 0.92. Bright sand, white walls and the sky roll off instead of washing out.
- **Grade:** contrast 1.1 and saturation 1.15. A per-channel curve (`adjustment_color_correction`) lifts the blacks a little, cools the shadows and warms the highlights.
- **Haze:** the default fog is thinner (0.0048, was 0.006) and glows towards the sun (`fog_sun_scatter`), so the middle distance keeps its colour. Missions that thicken the fog (storm, flood, smoke) still do.

Dusk (`dusk = true`, used by the Slag Run's smoke and Chrome Scar's dusk):
- ACES crushed their dark asphalt and slag to black, so dusk keeps Filmic.
- Contrast is gentler (1.04) and saturation 1.1, with the same curve.
- The shade is the sky's own colour: the smoke's brown, the violet dusk.

Check every road with `tools/render_missions.tscn`. It saves the chase view and a view from above the road for each mission, with the HUD hidden:

```bash
xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x540 res://tools/render_missions.tscn -- /tmp/missions [mission1 storm tanker gearjaw spillway glass_road slag_run chrome_scar]
```

The title picture (`art/menu/title.jpg`) has not been re-rendered. It is its own dusk scene, rendered with the Compatibility renderer.

## Auto-gun beam (built 2026-12-13)

The auto-gun fires about 8 times a second. Each hit used to flash the whole enemy, which strobed. Now hits show through the gun:
- **The beam:** a hot core with a soft additive glow, from the muzzle to what the gun is hitting. It stays on while the gun fires (1.6 fire intervals after the last shot) and follows the muzzle and the target every frame. Each shot pulses it wider and brighter, then it fades back.
- **Blocked shots:** when a shot hits a wall or another enemy, the beam ends there.
- **The target:** sparks at the hit point (at most every 0.12 s per enemy), the hit sound and the health bar.
- **No flash:** enemy bodies no longer flash. The escorted water tanker and the Remnant strongbox still flash when enemies hit them, as a warning that your escort is taking damage.

## Graphics levels (built 2026-12-17)

Phones differ a lot in power, so the look comes in three levels: **High** (the full look above),
**Medium** and **Low**. Only the look changes: collision, damage and AI are the same at every level.
Code: `scripts/graphics_settings.gd` (the levels and how they are applied), `scripts/graphics.gd`
(autoload: loads and applies the level, thins out particles as they appear), `World.apply_quality`
and `World.apply_sun_quality` (environment and sun), the global shader value `gfx_detail`
(0 Low, 1 Medium, 2 High) in `shaders/surface_noise.gdshaderinc`, and `scripts/frame_check.gd`.

| | High | Medium | Low |
|---|---|---|---|
| Render resolution (3D only; the HUD stays sharp) | 100% | 80% | 65% |
| Sun shadows | 80 m, 4 cascades | 50 m, 2 cascades, half the shadow map | off |
| Glow | full | one blur level fewer | off |
| Colour grading | full | full | contrast and saturation, no colour curve |
| Haze | glows towards the sun | same | no sun glow |
| Road, ground, flood shaders | full detail | Voronoi cells search 4 neighbours instead of 9; fine detail fades out nearer | no cell borders (no cracks), no fine detail, no bump: flat colours with the big features (patches, potholes, sand drifts, tufts) |
| Particles | all | 60% | 30% |
| Frame-rate cap | 60 | 60 | 30 |

- **Choosing:** the GRAPHICS button on the start menu goes LOW → MEDIUM → HIGH, applied at once and
  saved in `user://settings.json` (key `graphics`, next to `last_slot`).
- **First start:** Medium. In the first mission, 3 s after GO, the frame rate is measured for 8 s;
  below 45 fps the level steps down one (banner "GRAPHICS LOWERED: LOW"), is saved, and is measured
  again, until the game runs smoothly or the level is Low. Then the check is done for good
  (`graphics_checked`). Choosing a level in the menu also ends it.
- **Particles** keep their original amount in the meta key `gfx_amount`; a script that changes the
  amount of a running system later (a boss's smoke getting heavier) sets it unscaled.
- **Tools and tests** (anything started from `res://tools/`) run at High and never save the level;
  `GFX=low|medium|high` picks another level for them.
- New shaders with expensive detail should read `gfx_detail` (it is uniform across the screen, so its
  branches are free) and new particle systems need nothing: the autoload thins them out.

