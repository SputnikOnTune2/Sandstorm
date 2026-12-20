# Wasteland – Game Design Document

_Last updated: 2026-12-06_

## Vision
A 3D post-apocalyptic **arcade vehicle-combat** game. The setting is Mad Max mixed with steampunk (brass, steam, hand-built machines) and cyberpunk (neon, implants, drones, corporate ruins). Players pay with **XMR**, a fictional in-game currency styled after Monero (no real cryptocurrency).

Engine: **Godot 4** (decided 2026-12-03, see `docs/engine-comparison.md`). Mobile (touch) is a likely target.

## Decisions so far

| Topic | Decision |
|---|---|
| Dimension | 3D |
| Main activity | Vehicle combat; the car is the player's character |
| Camera | Third-person, behind the vehicle |
| Feel | Arcade: fast, forgiving, racing-game handling |
| Players | Single-player to start (multiplayer: Later) |
| Aiming | Main gun auto-aims at the nearest enemy ahead |
| Special weapon | One button with a cooldown (e.g. steam blast, neon EMP, harpoon spikes) |
| Skill moves | Ramming and boost |
| Structure | Missions on fixed tracks (no open world in the MVP) |
| Tracks | Real racing tracks with free steering (not lane-based runners) |
| On-foot / leaving the car | Later |
| Currency | XMR, fictional and in-game only |
| Towns | After every mission the player arrives in a different town (2026-12-03) |
| Trade | Each town makes its own product and wants specific products; prices differ, so trading between towns pays (2026-12-03) |
| Towns & trading scope | **MVP** (2026-12-03) |
| Route | **Fixed loop**: each mission leads to a set town (2026-12-03) |
| Cargo risk | **Damage in a mission breaks crates** (2026-12-03) |
| Art style | Low-poly (see `docs/art-style.md`) |
| Engine | Godot 4 |
| Mission 1: on loss | Restart the whole mission (no checkpoints) |
| Mission 1: truck attacks | Trucks fight back with dodgeable attacks, plus obstacles. Escort trucks: rear turret. Cargo truck: harpoon, broken free with boost |
| Mission 1: vehicle health | The player's vehicle has health; if it is wrecked, the mission is lost |
| Mission 1: length | Short for mobile, about 1–1.5 min |
| Mission 1: stars | ★ win · ★★ all escorts destroyed · ★★★ finish under the target time |
| Story ending | **None yet** (2026-12-06): the story keeps going, no final choice |
| Factions | The player makes every faction a bit better off, **equally** (2026-12-06) |
| Tribute | After Gearjaw every town pays its saviour **one free crate of its product per visit** (2026-12-06, built for zone 1) |
| Zone 2 | **Open map**, travel to any town; every road stays **hard** (2026-12-06, Later) |
| Zone 2 car | A new car that **starts at the maxed zone 1 stats**, upgradable again, **cargo from 4 crates** (2026-12-06, Later) |
| Zone 2: old car | **Recycled into the new car** after one round in zone 2: old car + 1,200 XMR + 6 crates of zone 2 goods. Replaces "kept" (2026-12-06) |
| Zone 2: Heat | +1 per round of all three towns, from the new car on, up to 3 (2026-12-06). Built 2026-12-07: enemies +15% health and damage per step, rewards +25%, and each road gets faster (flood, Smelter, Strongbox, swarms); see `docs/zone2.md` "Zone 2 Heat" |
| Zone 2: racks | 100 XMR each on the new car, as in zone 1 (2026-12-06) |
| Boilerback: spikes | A **Spikes** upgrade line on the new car: 1 ram plough (fitted with the car), 2 hub blades (600), 3 spiked plough (1,000) (2026-12-07, MVP for zone 2, built) |
| Boilerback: boiler | A **Boiler** upgrade line: nitro lasts 20% longer per level, 250 / 500 / 900 (2026-12-07, MVP for zone 2, built) |
| Zone 2: way back | **The Road Home**: Holdfast Dam → Sunrise Gate → Iron Mile → Gearjaw → Cinder Cross, one-way, **only in the Boilerback**. Hinge returns as its boss in the Tender (hunts, harpoons; nitro breaks the line). The real way back to zone 1; the prototype button stays only as a safety net (2026-12-18, built; see `docs/zone2.md` "The Road Home") |
| Zone 2: orders from the west | Zone 2 towns **order zone 1 goods** (water, jerky, glowchips) on their JOBS tab: one order at a time besides the road job, Boilerback only, handed over on arrival, 320–520 XMR (2026-12-18, built; see `docs/zone2.md` "Orders from the west") |
| Hinge: grudge | **+1 each time you win the Road Home** (up to 3): the Tender comes back with a coal mortar, then armour and a quicker harpoon, then outriders; +50 XMR per level. Step A of Hinge's arc (2026-12-20, built; see `docs/zone2.md` "Hinge's grudge") |
| Boilerback: spike drop | A third special weapon that drops spike strips behind you, ≈ 600 XMR (2026-12-07, **Later**) |
| Zone 2: back to zone 1 | Not for now; Later, through fetch missions for materials (2026-12-06) |
| Zone 2: difficulty | Not hard with the new car; rises over time (zone 2 Heat). The new car is affordable after one round thanks to the recycling deal, see `docs/zone2.md` "The money gap" (2026-12-06) |

## Core Loop (MVP)
Drive out → fight raiders and collect scrap → return to town → sell for XMR → upgrade the vehicle → unlock more dangerous areas.

_With towns (MVP, decided 2026-12-03):_ buy the local product → drive the mission road to the next town → sell cargo and scrap → repair and upgrade → pick up the next cargo.

## Player & Controls (touch)
- Left thumb: a floating joystick. Left/right steers, up = gas, down = brake / reverse (decided 2026-12-03; replaces separate gas and brake buttons).
- Right thumb: boost and special-weapon buttons.
- Shooting is automatic, with no aiming needed.
- Touch targets at least 48 px.
- **Pause (decided 2026-12-17):** a II button at the top right of every mission road (also Esc / P, and the phone's back button; the game also pauses when the app goes to the background). The pause menu has RESUME, RESTART ROAD, BACK TO <the town you set off from> and the graphics level. Restart and back ask for a second tap and count like losing the road: the scrap collected is kept, cargo and armour are as you set off. Code: `scripts/pause_menu.gd`; test: `tools/pause_test.gd`.

## World Structure
- MVP: **one desert zone** with a hub town plus several mission tracks.
  - **Replaced (2026-12-03):** instead of one hub town, the MVP has 3 towns on a fixed loop; every mission is the road to the next town.
- Towns and lore: see `docs/lore.md`.
- **Zone 2** (Later, decided 2026-12-06): past the Sunrise Gate, an **open map** instead of the fixed loop; three towns (one per faction), hard roads both ways, a new car. Draft: `docs/zone2.md`.
- Starting factions: Rustborn (scrap-gang nomads), Brass Covenant (steam-engineering guild, controls water), Neon Remnant (ex-corporate survivors), Ghost Drones (autonomous machines).

## Missions
MVP mission types:
1. **Chase a raider convoy** ← build first
2. **Escape the sandstorm**
3. **Protect a water tanker**

Rejected: "fuel running out" missions. Do not propose them again.

### Mission 1 – "Chase the Rustborn Convoy" (draft)
- **Story:** the Rustborn stole a water pump from the Brass Covenant. Catch the convoy before it reaches the fortress.
- **Length:** short, for mobile: about 1–1.5 minutes for a win (decided 2026-12-03; replaces the earlier 3–4 minute draft).
- **Flow:**
  1. The convoy starts with a head start; a distance bar shows the gap to the fortress.
  2. 3–4 raider bikes drop back as escorts. **Build (2026-12-03, after playtest feedback that the bikes were pointless):** they ride beside the player, outside the auto-gun's forward cone, and lunge in. The player rams them sideways, uses the steam blast, or brakes so they overshoot into the gun.
  3. The trucks drop obstacles: wrecks, spike traps, oil slicks.
  3a. The trucks also fight back with **dodgeable attacks**. Every attack is telegraphed (a visible wind-up or warning) and can be avoided by steering or boosting.
      - Escort trucks: **rear turret** that fires bursts after a visible wind-up.
      - Cargo truck: **harpoon** that latches on and pulls the player in; break free with **boost**.
  4. The convoy is 2 escort trucks plus the cargo truck at the front. Wreck them one after another.
  5. Stop the cargo truck before the fortress gate = win. If it reaches the gate, or the player's vehicle is wrecked (health reaches zero) = lose, **restart the whole mission** (no checkpoints).
- **Track:** canyon → dry riverbed → ruined highway, with shortcuts for skilled drivers.
- **Rewards:** scrap per destroyed vehicle, an XMR bonus for a fast finish.
- **Stars:** ★ = win · ★★ = also destroy all escorts (bikes + both escort trucks) · ★★★ = also finish under the target time (value set in playtesting).
- **Build status:** first playable build done (2026-12-03). See `docs/mission1.md` for what's built and the current balance values.
- **Prototype values (not final, tune in playtests):** convoy 20 m/s with a 400 m head start; trucks are armoured (auto-gun does 50%, so ramming matters); 3-star time 1:30; scrap 5 / 20 / 40 per bike / escort / cargo; +50 XMR for a fast finish.

### Mission 2 – "Protect the Water Tanker" (built 2026-12-03)
- **Road:** Sump City → Static Mile (fixed loop).
- **Story:** Clerk Ordway sends a Brass Covenant water tanker to Static Mile, where water is wanted. The Rustborn want it too. You're the escort.
- **Track:** salt flats → dune pass → old corporate causeway into Static Mile. About 1.7 km, roughly 1.5 minutes.
- **The tanker** drives the road on its own, has its own health, and **waits for you** (decided 2026-12-03): if you fall far behind or race far ahead, it slows down and is exposed.
- **Attackers (decided 2026-12-03):** the raider bikes (as in Mission 1) and **siphon raiders**: buggies that latch onto the tanker's side and drain it until a hard hit (ram or steam blast) knocks them off. They come back until wrecked.
- **Win:** the tanker reaches Static Mile. **Lose:** the tanker is destroyed or your car is wrecked (restart the whole mission).
- **Stars (decided 2026-12-03): tanker health on arrival.** ★ arrives · ★★ above 50% · ★★★ above 80%.
- **Rewards:** scrap per wrecked raider; a Covenant delivery fee of 40 XMR + up to 60 for the water that arrives (placeholder).
- Build notes and balance: `docs/mission2.md`.

### Mission 3 – "Escape the Sandstorm" (built 2026-12-04)
- **Road:** Static Mile → Cinder Cross. It closes the fixed loop.
- **Story:** a huge sandstorm rolls in over Static Mile and the Neon Remnant shut their doors. Race it to Cinder Cross.
- **Track:** corporate ruins → open desert (crosswinds, wrecks on the road) → the burnt-out highway into Cinder Cross. About 1.9 km, roughly 1 minute.
- **The storm (decided 2026-12-04):** a wall that chases you and speeds up (and closes in faster if you get far ahead). Inside it: thick fog, gusts, and **armour loss every second** (so crates break too). You only lose if the car is wrecked.
- **Ghost Drones (decided 2026-12-04):** the fourth faction appears. They fly out of the storm, overtake you and drop charges: a red ring marks the spot, then it explodes. Dodge, or shoot them down.
- **Crosswinds** in the open desert: a warning, then a sideways push for a moment.
- **Win:** reach Cinder Cross. **Lose:** your car is wrecked (restart the whole mission).
- **Stars (decided 2026-12-04): time.** ★ escape · ★★ under 1:10 · ★★★ under 1:00 (placeholders set from autopilot runs).
- **Rewards:** scrap per drone; XMR bonus 25 (★★) / 50 (★★★) (placeholder).
- Build notes and balance: `docs/mission3.md`.

### Mission 4 – "Breaking Gearjaw" (first build 2026-12-05)
- **Road:** a second road from Cinder Cross, through the Rustborn fortress and out east. Fixed difficulty (no Heat), meant for an almost maxed car.
- **Parts:** The Killing Floor (wall mortars, bike swarms, a closing gate: **armour**) → The Furnace Gate (smoke wall, flame gates: **engine**) → Old Mother, the warlord's 3-car land-train, to the Sunrise Gate (**firepower**).
- **Decided 2026-12-05:** no checkpoint (restart the whole road) · after the win: back to **Cinder Cross** (zone 2 later) · unlocked **after the first lap** (Heat 1+). Chosen in Cinder Cross on the **EAST ROAD** tab, with a readiness check.
- Rewards: 600 XMR and Old Mother's skull on the bonnet for the first win, 150 XMR after that. Doesn't count as a lap (no Heat).
- **Changed 2026-12-06 (playtest: Old Mother always got away):** drivable from **every zone 1 town** (back to the town you started in) · the Iron Mile is **twice as wide** and **about 20% longer** · 3 stars under 2:45.
- Design, build notes and balance: `docs/gearjaw.md`.

### Zone 2 – "The Spillway" (first slice built 2026-12-06)
- **Road:** Sunrise Gate → Holdfast Dam, one-way, chosen on the new **map screen** (Cinder Cross, EAST ROAD tab, *Through the Sunrise Gate*, once Gearjaw is broken). Fixed difficulty, tuned for the maxed zone 1 car.
- **What happens:** you blow the old weir and race the flood wave down the dry riverbed (gorge, drowned town, mudflats with mud patches, the dam). Tests the **engine**.
- **Holdfast Dam** (Brass Covenant, Warden Pell): valves cheap, scrap plate wanted. First arrival = its favour, then tribute on every visit.
- Build notes and balance: `docs/zone2.md`.

### Zone 2 – "The Slag Run" (built 2026-12-06)
- **Road:** Holdfast Dam → Rustcradle (one direction so far). A clan duel against **the Smelter**, Rustcradle's champion war rig, through the old foundry's slag field: slag pools, slag geysers, slag poured from gantries, clan buggies. Tests the **armour**.
- **Win:** reach Rustcradle before the Smelter (or wreck it, then drive in). **Lose:** wrecked, or the Smelter gets there first.
- **Rustcradle** (free Rustborn clans, Gristle): scrap plate cheap, coolant wanted. Favour on the first arrival, then tribute.

### Zone 2 – "The Glass Road" (built 2026-12-06)
- **Road:** Holdfast Dam → Lumen Vault (one direction so far). A fused-sand plain of "company property": relay pylons launch wasp swarms as you pass; the wasps circle you where the auto-gun can't reach and dive for zaps. Ghost Drones drop charges, glass sheets take the grip away. Tests the **special weapon**: a steam blast clears a swarm, rockets lock onto the pylons and break them before they wake.
- **Lumen Vault** (Neon Remnant, Liaison Oriel, a hologram): coolant cheap, steam valves wanted. Favour on the first arrival, then tribute.

### Zone 2 – "Chrome Scar" (built 2026-12-07)
- **Road:** Lumen Vault → Rustcradle (one direction so far). A robbery on the old corporate road: shoot the four chrome locks off the Remnant's armoured hauler, **the Strongbox**, before it reaches the Remnant checkpoint. Sentinel escort cars sit ahead of you and shoot back; the hull discharges if you ride beside it. Tests the **auto-gun**: the locks take only 25% from the steam blast and rockets.
- **Win:** crack the strongbox, then reach Rustcradle (with its coolant: up to 2 crates, if there's room). **Lose:** wrecked, or the strongbox reaches the checkpoint. Stars by how fast you crack it.
- Closes the triangle: Sunrise Gate → Holdfast → Lumen Vault → Rustcradle visits all three zone 2 towns (round 1). Arriving in Rustcradle by Chrome Scar first does its favour, with its own line from Gristle.

## Prototype
- **Prototype 1 – driving & combat feel** (MVP spike): arcade car, touch controls, chase camera, auto-gun, boost, ramming, steam blast, dummy targets. See `docs/prototype.md`. Playtested 2026-12-03: driving feels good; the auto-gun may be too strong.
- **Mission 1** first playable build: see `docs/mission1.md`.

## Towns & Trading (MVP)
Decided 2026-12-03: after every mission you arrive in a different town; each town makes one product and wants others; prices differ, so trading pays. Towns and trading are **MVP**, the route is a **fixed loop**, and **damage in a mission breaks crates**. Prices, cargo size and the crate-loss rate below are first values to tune in playtests.

**Route (fixed loop):** the missions are the roads between towns:

| Road (mission) | From → to | Fits because |
|---|---|---|
| Mission 1: Chase the convoy | Cinder Cross → Sump City | You bring the stolen pump back to the Covenant |
| Protect a water tanker | Sump City → Static Mile | Water is what Static Mile wants |
| Escape the sandstorm | Static Mile → Cinder Cross | Closes the loop |

**Goods** (each town wants what the previous town on the loop makes):

| Good | Made in (cheap) | Wanted in (premium) | Elsewhere |
|---|---|---|---|
| Cactus jerky | Cinder Cross: 10 XMR | Sump City: 40 XMR | 20 XMR |
| Water | Sump City: 15 XMR | Static Mile: 60 XMR | 30 XMR |
| Glowchips | Static Mile: 25 XMR | Cinder Cross: 100 XMR | 50 XMR |
| Scrap (from wrecks) | — | Sells everywhere | 1 XMR per scrap point |

Rule of thumb: 50% of the base price where it's made, 200% where it's wanted, 100% elsewhere. Driving the loop in order pays every time; driving backwards doesn't.

**Cargo:** the car starts with 4 crate slots. Cargo racks add one slot each for a fixed 100 XMR, up to **10 crates** (decided 2026-12-05). Full cargo pays 120–300 XMR per road, on top of scrap and mission rewards.

**Risk (decided):** damage in a mission breaks crates. Value now: **one crate per 40 damage** (25 broke 3 of 4 crates on almost every autopilot run, which made trading pointless; 40 breaks 0–2). That ties combat to trade: driving well protects your profit.

**Town screen:** a 2D screen with the trader's portrait and a greeting, the market (buy / sell, sell scrap, SELL ALL: every crate at this town's price plus the scrap, in one press), the garage (repair) and the road on. No 3D town.

A clearly marked **"skip road (prototype)"** so the whole loop can be tested. Cargo racks are built (workshop): 100 XMR per extra crate, up to 10 crates. The crates on the car are smaller so all 10 fit (4 in the bed corners, 2 in the middle, 4 on the rack shelf).

**Other first values:** new game starts with 100 XMR and 4 crate slots; repairs cost 0.5 XMR per armour point; armour carries over between roads (repair in town); losing a mission restarts it with the cargo and armour you set off with. **Lost roads keep their scrap (decided 2026-12-05, after a Heat playtest):** the scrap you collected before losing is yours, so after a few tries you can go back to town, sell it and buy the upgrade you were missing; nobody gets stuck.

## Economy (to be detailed)
- Sources: scrap from destroyed vehicles, mission rewards, time bonuses, **trading profit** (see Towns & Trading).
- Sinks: **vehicle upgrades** (see Progression), repairs, **buying trade goods, cargo racks** (see Towns & Trading).

## Progression
Vehicle upgrades, bought in the town **workshop** (built 2026-12-04; values as proposed and decided 2026-12-04):

| Upgrade | Per level | Levels | Prices (XMR) |
|---|---|---|---|
| Armour plating | +20 max armour (fewer crates break) | 3 | 150 / 350 / 700 |
| Engine | +2 m/s top speed, boost refills 25% faster | 3 | 150 / 350 / 700 |
| Auto-gun | +20% damage | 3 | 150 / 350 / 700 |
| Steam blast | cooldown −12%, radius +2 m | 3 | 150 / 350 / 700 |
| Cargo racks | +1 crate slot (up to 10 crates) | 6 | **100 each** (fixed price, decided 2026-12-05) |

Everything maxed costs about 5,600 XMR (racks: 6 × 100), which is several laps of the loop (one lap brings ~500–800 XMR including trade). Upgrades are saved, and they apply in every mission.

**Special weapon (decided 2026-12-04): one or the other.** The steam blast comes with the car; the **rocket launcher** (500 XMR) is bought once in the workshop, and you can swap between them there at any time. The "Special weapon" upgrade levels apply to whichever is equipped (cooldown, and the blast radius: +2 m steam / +1 m rocket splash).

| | Steam blast | Rocket launcher |
|---|---|---|
| What it does | Damages everything within 14 m of the car (35) | A homing rocket at the auto-gun's target: 60 damage, 30 splash within 5 m |
| Good against | Bikes at your side, siphons on the tanker | Trucks (rockets ignore their armour against the gun), siphons at range |
| Autopilot | Mission 1: 10/12 wins · Tanker ★★ · Storm ★★★ | Mission 1: 6/12 (no answer to the bikes) · Tanker ★★★ · Storm ★★★ |

**Nitro (decided 2026-12-04):** the boost is now called **nitro**: an ignition whoomp and a burning roar while it lasts (it used to be a steam hiss). The cyan flame from the stacks stays.

**Balance (autopilot, everything maxed):** all three missions become easy (Mission 1 won in 35–49 s, the tanker and storm always ★★★). That's intended as the end state of the first lap. Next: harder missions for a fully upgraded car, see the proposal in `docs/endgame.md`.

**The Boilerback (built 2026-12-07):** the zone 2 car, built by Gristle at Rustcradle from the old car once all three zone 2 towns are visited (old car + 1,200 XMR + 4 scrap plate + 2 coolant, one-way). It starts with the four old lines at level 3 and takes three more (400 / 800 / 1,500 XMR each), plus **Spikes** and the **Boiler**; racks start again at 4 crates. Details, stats and balance: `docs/zone2.md`, "The Boilerback".

**Enemy health bars (decided 2026-12-05):** bigger enemies (60+ health: escort and cargo trucks, siphon raiders, Ghost Drones) show a small health bar over them, green → yellow → red, flashing white on a hit. **Changed 2026-12-06:** a bar only shows while the enemy is within reach of the auto-gun (60 m); bars far down the road were clutter. Boss bars on the HUD are unchanged. Bikes don't (they die fast, and the bars would clutter the screen).
**Tribute (decided and built 2026-12-06):** once you've broken Gearjaw you're the Gearbreaker, and every arrival in a town leaves **one free crate of its product** at the market (button *TAKE IT*, waits until you have room, one per visit). Details: `docs/zone2.md`.
**Heat (decided 2026-12-05, built):** every finished lap of the loop (arriving back in Cinder Cross) raises Heat by 1, up to 3. Per level: enemies +20% health and +10% damage, a few more enemies per road, and rewards (scrap and XMR bonus) +25%. Details and the table: `docs/endgame.md`.

**Save slots (built 2026-12-06):** the game is saved in one of **3 slots**. The start menu shows each slot (town, XMR, Heat, stars, trophies, when it was last saved) with *PLAY* and *DELETE* (press twice: the first press turns it into *SURE?* for 3 s); an empty slot offers *NEW GAME*. *CONTINUE* plays the slot you played last (remembered on the device). A save from an older build (one file) becomes slot 1. Starting over in a used slot means deleting it first, so a new game never overwrites a journey by accident.

**Job board (decided and built 2026-12-18, MVP+):** every town has a **JOBS** tab. The town posts up to 3 optional jobs for the roads out of it, in its trader's voice, and pays on arrival. It gives a maxed car something to chase, using roads that already exist.

- **One job at a time.** TAKE JOB takes one, SWAP exchanges it for another, DROP gives it up.
- **Where it counts:** the job only counts on its own road. A failed try keeps it (try again).
- **Rewards:** paid when you arrive on a won road. About 80–120 XMR in zone 1, 150–250 in zone 2. They are not scaled by Heat.
- **After a job is done:** it leaves the board. Once every job of a town is done, the board starts again.
- **Goals:**
  - wreck N of an enemy kind (counted by the mission);
  - arrive under a time;
  - arrive with a share of armour;
  - get 3 stars;
  - deliver N crates of a good with none broken on the way.
- **On screen:** the job taken shows in the town's road panel, on the map's road panel, and as a line under the armour bars while driving its road (with a count, e.g. "3 / 4"). The arrival message says JOB DONE (+XMR) or "not done, try again".
- **Jobs per town:** 3–4. Gearjaw's job ("come back with half your armour") appears from Heat 1.
- **Targets:** set from autopilot kill counts. For example, Mission 1 has only 4 bikes at Heat 0, and the glass roads produce about 46 wasps per run.
- **Code:** `TradeData.JOBS`, GameState `jobs_posted / take_job / _check_job`, `Mission.kills`. Test: `tools/jobs_test.gd`.

## Out of Scope (MVP)
- Multiplayer (Later)
- Leaving the vehicle / on-foot looting (Later)
- Manual-aim mode (Later)
- Open world
- Convoy trading routes (Dream). ⚠ **Conflict (2026-12-03):** trading between towns is now decided. This line meant a bigger system (your own convoy of trucks on trade routes); it stays Dream unless decided otherwise.
- Real cryptocurrency payments

## Open Questions
1. Mission 1 balance after a human playtest: turret damage, harpoon, 3-star time.
2. Auto-gun strength: trucks now take 50% gun damage. Is that enough, or should the gun itself be weaker?
3. A harder second lap of the loop ("upgrades unlock harder missions"): once the car is upgraded the missions get easy. **Proposal (2026-12-05), see `docs/endgame.md`:** (A) *Heat*: each lap makes the three roads harder and pay more (**decided and built 2026-12-05**); (B) the gate road **"Breaking Gearjaw"**: one very hard road through the Rustborn fortress, only beatable with an almost maxed car (armour, engine and gun/rockets are each tested in one part, with a boss train "Old Mother" at the end); (C) zone 2 behind it (Later). B is built (`docs/gearjaw.md`). C: open map, new car, no ending yet (decided 2026-12-06), see `docs/zone2.md`.

