# Zone 2 – past the Sunrise Gate (design draft)

_Started 2026-12-06, refined 2026-12-06 (plan only, nothing built). Tag: **Later** (large). Decided points are marked; everything else is a proposal. Names: see `docs/lore.md`._

## Decided (2026-12-06)
| Topic | Decision |
|---|---|
| Ending | **No ending yet.** The story keeps going; no final choice, no last boss |
| Story direction | The player makes **every faction a bit better off, equally**. Nobody wins, nobody is wiped out |
| Tribute | Each town pays the player **tribute as their saviour: one free crate of its own product on every visit**. **Built for zone 1** (see below) |
| Zone 2 map | **Open**: a map screen, travel to any town along its roads |
| Zone 2 roads | Still **hard**, every one of them (no easy "home" road) |
| New car | Bought in zone 2. It **starts at the stats of the maxed zone 1 car** and can be **upgraded again**. **Cargo starts at 4 crates** again |
| Old car | ~~Kept, switch back~~ → **recycled into the new car** (decided 2026-12-06, later the same day: the first car would soon be obsolete anyway). Trading it in makes the new car cheaper |
| When | **One round with the old car** (all three zone 2 towns), **then** the option to upgrade into the new car |
| Back to zone 1 | Not open for now. **Later**, with a reason: missions that fetch materials from zone 1 |
| Zone 2 difficulty | The roads are **not hard with the new car**, and they **get harder over time** (a zone 2 Heat) |
| Known problem | You can only afford the new car and its upgrades **after a few loops**. Answer: the recycling deal and the one round before it, see "The money gap" |

## Tribute (built 2026-12-06, zone 1)
- Breaking Gearjaw (Old Mother's skull on the bonnet) makes you **the Gearbreaker**. With Hinge's train gone, each zone 1 town is a little better off, and pays for it:

| Town | What got better | Tribute (1 crate per visit) | Trader says |
|---|---|---|---|
| Cinder Cross | No more Rustborn road fees | Cactus jerky | _"No road fees since Hinge fell, love. One crate's on the house for the Gearbreaker."_ |
| Sump City | The pumps run without raids | Water | _"The pumps run without raids now. The guild logs one barrel as "debt of honour"."_ |
| Static Mile | Covenant water arrives on time | Glowchips | _"Our water arrives on time now. Please accept this complimentary loyalty allocation."_ |

- **How it works:** every arrival in a town leaves one free crate waiting at the market (_"Tribute for the Gearbreaker: 1 free crate of …"_, button **TAKE IT**). It waits until you have room, so you can sell first and then take it. An untaken tribute is gone when you drive on (one per visit, no stacking). The arrival popup says it too.
- **Value:** 10–25 XMR where it's made, 40–100 XMR where it's wanted. A thank-you, not a new income: a lap of tribute is worth about 1–2 crates of profit.
- Code: `GameState.tribute_ready / take_tribute()`, `TradeData.SAVIOUR_TROPHY`, a `"tribute"` line per town. Checks in `trade_test`.

## Zone 2 proposal

### Getting there
Win Gearjaw → the Sunrise Gate opens. Proposal: from then on the EAST ROAD tab in Cinder Cross takes you **through** Gearjaw to zone 2 (until zone 2 is built, back to Cinder Cross as now). It's one-way for now (decided): no road back yet.

**Later: back to zone 1 for a reason (decided as the direction).** Fetch missions: a zone 2 town needs something only zone 1 has, e.g. Holdfast Dam needs Covenant brass fittings from Sump City for a tier-2 upgrade, or Lumen Vault wants glowchips reflashed in Static Mile. The road back opens for that job, and zone 1 keeps its own Heat. **Built 2026-12-18** as the Road Home plus "Orders from the west" (below), paid in XMR (no upgrade unlocks).

### The map (open)
A 2D map screen instead of the fixed loop: towns are pins, roads are lines, tap a road to drive it. Each road is a mission track, drivable in **both directions** (the same track driven backwards, with its own enemies per direction).

**Look (redrawn 2026-12-17):** an old surveyor's chart, with burnt edges. The land is drawn by `shaders/map_land.gdshader`: contour lines over shaded dunes and ridges along the north edge. Each road's country is painted in:
- the Spillway's dry riverbed, running down to Holdfast's reservoir;
- the glass plain;
- the slag field, with glowing seams;
- the Remnant's ruined grid round Lumen Vault;
- Rustcradle's scrapyards.

On top, `scripts/map_screen.gd` (MapView) draws:
- **roads:** curved, with a dark casing. Unbuilt roads are dashed, one-way roads have chevrons, and the selected road glows cyan.
- **the Sunrise Gate's wall,** with an arrow west to Cinder Cross.
- **town badges** in faction colours, with icons: a gear for the Covenant, a chip for the Remnant, a forge flame for the clans, an arch for the gate.
- **a pulsing YOU ARE HERE.**
- **a compass.**

The road names are dark plates with a brass edge.

**New car marker:** until the Boilerback is bought, Rustcradle has a pulsing ring and a "NEW CAR · BOILERBACK" badge.
- The badge's status reads "towns n / 3", "deal open", or, in magenta, "READY TO BUY".
- The side panel spells out what Gristle's deal still needs.
- Both disappear once the car is bought.

```
   Sunrise Gate ── Spillway ── Holdfast Dam
                                /        \
                       Slag Run          Glass Road
                              /            \
                     Rustcradle ── Chrome Scar ── Lumen Vault
```

### Towns: one per faction (equal)
| Town | Faction | Pitch | Makes | Wants |
|---|---|---|---|---|
| **Holdfast Dam** | Brass Covenant | The guild's mother house: a cracked dam holding back the last river | Steam valves | Scrap plate |
| **Lumen Vault** | Neon Remnant | A sealed data bunker; the old board still meets by holo-screen | Coolant | Steam valves |
| **Rustcradle** | Rustborn | A scrapyard camp of clans that never bowed to Hinge | Scrap plate | Coolant |

Each town gets a **favour** the first time you arrive (the road you came by *is* the favour, e.g. you bring the dam its stolen sluice gear). After that it pays tribute like the zone 1 towns. Zone 1 goods sell here at "elsewhere" price, so a full truck from zone 1 is worth bringing.

### Roads (one main test each)
| Road | Between | Idea | Tests |
|---|---|---|---|
| **The Spillway** | Sunrise Gate ↔ Holdfast | Race down a dry riverbed ahead of the dam's flood wave | Engine |
| **The Glass Road** | Holdfast ↔ Lumen | A fused-sand plain marked "company property": Ghost Drone swarms | Special weapon |
| **Chrome Scar** | Lumen ↔ Rustcradle | A Remnant armoured convoy you have to rob (or escort, depending on the direction). Built Lumen → Rustcradle: rob the Strongbox | Gun |
| **The Slag Run** | Rustcradle ↔ Holdfast | Rustborn clan duel: a race through a slag field against a rival war rig | Armour |

### The new car: recycled from the old one (decided direction)
At Rustcradle the clans recycle your worn-out zone 1 car and the salvaged boiler of Old Mother into a new war rig, the **Boilerback**. Your old car's parts go into it, so it **starts at the old car's maxed stats**. The cargo racks don't fit the new frame, so it starts with **4 crates** again.

| | Zone 1 car (maxed) | **Boilerback** at start | Boilerback maxed |
|---|---|---|---|
| Armour | 160 | 160 | 220 |
| Top speed | 36 m/s | 36 m/s | 42 m/s |
| Gun | +60% | +60% | +120% |
| Special weapon | level 3 | level 3 | level 6 |
| Cargo | 10 crates | **4 crates** | 10 crates |

- **The deal (decided):** your old car + **1,200 XMR** + **6 crates of zone 2 goods** (4 scrap plate, 2 coolant). The full price would be about 3,000; the old car is worth about 1,800 as parts. The crates make you trade on your first round, which fits the recycling story.
- **When:** the option appears in Rustcradle **after one round with the old car** (all three zone 2 towns visited). Story: the clans want to see what your car can do before they cut it up.
- It's **one-way**: the old car is gone (decided: it would soon be obsolete). The skull of Old Mother moves to the new bonnet.
- Its own upgrades: 3 more levels each (same per-level steps, prices ≈ 400 / 800 / 1,500), racks back up to 10 crates.
- Lore proposal: the Rustcradle mechanic **Gristle**, who never throws a bolt away. _"Your old girl's got good bones. I'll put 'em in something meaner."_

## The money gap (answered by the recycling deal)
You arrive in zone 2 with a maxed car and little XMR (everything maxed costs ≈ 5,600). Bought outright, the new car would cost ≈ 3,000, its upgrades ≈ 11,000 more.

1. **Zone 2 starts at "Heat 0", tuned for the maxed old car.** Hard but fair, like Gearjaw (the maxed car wins about 2 in 3). With the new car the same roads are easy. That fits the decision "not hard with the new car".
2. **One round with the old car pays for the new one.** With 10 crates and zone 2 prices, a round brings about 1,500 XMR, more than the 1,200 XMR the deal needs, and the 6 crates come from the same trading.
3. **Zone 2 Heat only starts counting once you have the new car.** After that, Heat +1 each time you've visited **all three towns** (a "circuit" replaces the lap on the open map), up to 3. You can't get stuck: the difficulty never outruns your car.

| | Zone 1 lap (now) | Zone 2 round, old car (10 crates) | Zone 2 round, new car (4 crates at first) |
|---|---|---|---|
| Road rewards + scrap | ≈ 300 | ≈ 600 | ≈ 600 (more with Heat) |
| Trade profit | ≈ 300–500 | ≈ 700–900 | ≈ 300–350, rising with racks |
| Tribute (after each town's favour) | ≈ 50 | ≈ 150 | ≈ 150 |
| **Total** | **≈ 650–850** | **≈ 1,450–1,650** | **≈ 1,050–1,100 at first** |

| Goal | Cost | When |
|---|---|---|
| The Boilerback | old car + 1,200 XMR + 6 crates | after round 1 |
| Racks back to 10 crates | 6 × 100 | round 2 (cheap on purpose, so trading pays again quickly) |
| A first level of every upgrade | ≈ 1,600 | rounds 2–3 |
| Fully upgraded | ≈ 11,000 | ≈ 8–9 rounds, while the Heat climbs, as in zone 1 |

### Effort
| Piece | Effort |
|---|---|
| Map screen + open travel (replaces the fixed loop in zone 2) | Medium |
| 4 roads, both directions | **Large** (one road ≈ one zone 1 mission) |
| 3 towns, 3 goods, favours | Small–medium (town screen is reused) |
| New car (model, second upgrade set, the recycling deal at Rustcradle) | Medium |

Suggested order: map screen with 1 town and 1 road (the Spillway) → the new car → the other towns and roads.

## First slice built (2026-12-06)
The map screen, one road and one town, playable from Cinder Cross.

| Piece | What's built |
|---|---|
| Getting in | Cinder Cross, EAST ROAD tab: once Gearjaw is broken, **THROUGH THE SUNRISE GATE** next to *GEARJAW AGAIN* (the readiness check is hidden then), with the warning that no road leads back yet |
| Map screen | Pins for the Sunrise Gate, Holdfast Dam, Rustcradle and Lumen Vault (the last two "not built yet"), roads as lines (solid when built, dashed when not, an arrow on one-way roads), a button on each road from where you are, and a panel with the route, what it tests, the best stars and **DRIVE** |
| Roads | Stored as map roads between pins (`TradeData.MAP_ROADS`), drivable both ways unless one-way. The Spillway is **one-way** (Sunrise Gate → Holdfast), so there's no way back to zone 1 |
| **Holdfast Dam** | Brass Covenant town: **Warden Pell**, sluice warden. Makes **steam valves** (base 50), wants **scrap plate** (base 60); **coolant** (base 70) is listed too. The market shows the zone's goods plus whatever you brought. In zone 2 the road panel is **OPEN THE MAP** and there's no Heat (it starts with the new car) |
| Favour and tribute | The first arrival is Holdfast's favour (your weir refilled its reservoir): a line from Warden Pell, and from then on a valve crate as tribute on every visit |
| **The Spillway** (≈ 2.5 km, ~57 s) | At GO you blow the old weir; a **flood wave** chases you down the dry riverbed: gorge → drowned town (wrecks) → mudflats (**mud patches**: strong drag, half while the nitro burns) → up to the dam. Mudlark bikes in 4 waves (45 health). The water: **37 → 46.5 m/s** over 25 s, catches up when you're far ahead, 14 damage/s inside. **Once it has caught you** it moves at 75% of your speed (at least 8 m/s), so driving on gets you out, nitro or not; after it lets go it starts again at 30 m/s and needs 8 s to get back to full speed (no catching up meanwhile). Bikes it catches are swept away |
| Rewards | 120 XMR + 40 (★★) / 80 (★★★); first win +200 (the favour). Stars: ★ reach the dam · ★★ under 1:03 · ★★★ under 0:57 |
| Prototype | In a zone 2 town with no built road on, the map offers **BACK TO CINDER CROSS (prototype)**, so nobody gets stuck while zone 2 is unfinished |

**Balance (autopilot `tools/spillway_test.gd`; `NO_NITRO=1` never uses the nitro):**

| Car | Result |
|---|---|
| Maxed + steam blast | 2/2 won, 2–3 stars, 144–145 armour left of 160 |
| Maxed + rockets | won, 3 stars (56.8 s), 136 left |
| Maxed, **no nitro** | 2/2 won, 1 star (69.9 s): caught, drove back out, 9 flood damage |
| Everything level 2 | 2/2 won, 2 stars |
| Everything level 1 | won, 1 star |

2026-12-06, playtest: once the water had you, nobody got out again without nitro, and the bikes made it worse. Now it stays just as fast for a driver who keeps ahead of it (the stars still ask for that: 2★ under 63 s, 3★ under 57 s), but getting caught costs time and some armour instead of the run. Earlier, before this change: maxed 3/3 won with 49–92 armour left, level 2 0/2. The maxed car cruises at about 43 m/s, so the water has to go faster than that by the end: the first values (31 → 38 m/s) were far too slow.

A nitro upgrade to buy could come later (the engine upgrade already refills the nitro faster), most likely in the new car's upgrade set.

## Second slice built (2026-12-06): the Slag Run and Rustcradle
Holdfast Dam → Rustcradle, one direction for now (`"built_one_way"`: the way back is drawn on the map, marked "only built from Holdfast Dam so far").

| Piece | What's built |
|---|---|
| **The Slag Run** (≈ 2.6 km, ~63 s) | A clan duel: the Rustcradle clans let nobody in who hasn't beaten their champion, **the Smelter**, to the camp. Start line with clan banners → **slag field** (causeways between glowing slag pools) → **the vents** (slag geysers) → **the old foundry** (gantries pour slag onto the road) → the run in to Rustcradle's gate. Tests the **armour**. Black slag ground, smoky sky |
| **The Smelter** (`WarRig`) | A heavy war rig with a glowing crucible; starts 35 m ahead of you in the middle of the road. 1,400 health, the auto-gun does 20% (wrecking it is a bonus, not the plan). It drives through the slag unharmed. **Swing:** beside you, its side lamps flash for 0.7 s, then it swings into you (16 damage, a hard shove sideways). **Block:** with you right behind it, it drifts into your lane for up to 3 s, then holds its line for 3.5 s (your chance). **Slag:** with you behind it, it tips slag out every 4.5–6.5 s (a small pool that cools after 9 s) |
| Its speed | Ahead of you **32 m/s** (slower than the maxed car even without nitro, so you can always get past). Behind you it hunts at **40 m/s** (catches a car without nitro, not one on nitro); more than 45 m behind, up to 46. Beside you it matches your speed; after a swing it drops back (27 m/s for 0.8 s) |
| **Slag pools** (`SlagPool`) | 22 damage/s and a little drag while you're in one. Staggered left and right, now and then on both sides with a gap in the middle |
| **Slag geysers** (`SlagGeyser`) | Rows of two; each erupts every 4.5 s, the two take turns. Warning: 1.2 s of bright glow and bubbling (and *GEYSER ABOUT TO BLOW!*), then 1 s of eruption: 22 damage once and a throw up and sideways |
| **Pouring gantries** | Each gantry tips two ladles once, timed for where you'll be: one on your line, one beside it. Orange rings, 1.6 s fuse, 15 damage |
| **Clan buggies** (`ClanBuggy`) | Orange buggies that ride like the raider bikes (flank and swipe, the swipe shoves you towards the slag), 60 health, 3 waves (2, 3, 2) |
| Win / lose | Win: reach Rustcradle before the Smelter (wrecking it settles the duel, but you still drive in). Lose: wrecked, or the Smelter gets there first |
| Rewards | 130 XMR + 40 (★★) / 80 (★★★); wrecking the Smelter +150; first win +200 (the favour). Stars: ★ win · ★★ under 1:06 · ★★★ under 1:01 |
| **Rustcradle** | Free Rustborn clans' scrapyard camp. Trader **Gristle**, clan mechanic. Makes **scrap plate** (30 here), wants **coolant** (140). Favour: you beat the Smelter. Then a plate crate as tribute on every visit. One of Gristle's lines hints at the new car (_"See all three towns out here, then come back. I'll show you something meaner."_); the deal itself isn't built yet |
| Prototype | Rustcradle has no built road on yet, so its map shows **BACK TO CINDER CROSS (prototype)**. Holdfast doesn't any more (the Slag Run leads on) |

**Balance (autopilot `tools/slag_run_test.gd`, same options as the Spillway's):**

| Car | Result |
|---|---|
| Maxed + steam blast | 4/4 won, 2 stars (~63 s), 44–80 armour left of 160 |
| Maxed + rockets | 2/2 won, 2 stars, 61–104 left |
| Maxed, **no nitro** | lost: the Smelter gets there ~40 m first (81 s) |
| Everything level 2 | lost: wrecked after ~37 s |

The duel was first too easy (the rig at 37 m/s was left behind and never came close), then the blocking was too strong (stuck behind it the whole road, it got shot to pieces from behind). Now it hunts you down whenever you slow, and passing it needs a gap in its blocking. Damage comes mostly from the poured slag and the swings. The bot dodges poorly; a person dodges more rings, but loses more to the rig, so this should be "hard but fair" for the maxed car. Without nitro the rig can't be beaten, unlike the Spillway's flood (it's a race, and the nitro is part of the car).

## Third slice built (2026-12-06): the Glass Road and Lumen Vault
Holdfast Dam → Lumen Vault, one direction for now (like the Slag Run).

| Piece | What's built |
|---|---|
| **The Glass Road** (≈ 2.45 km, ~56 s) | A plain of fused sand, all of it "company property": the company fence → **the glass plain** (30 m wide, glass spires) → **the relay field** (pylons close together) → chrome ruins up to Lumen Vault. Tests the **special weapon**. A hard white sky, pale ground |
| **Relay pylons** (`RelayPylon`) | 8 white masts on the road's edge with a dish and a red beacon (3 on the plain, 5 in the field). **As you pass one**, it launches a swarm of **6 wasps**, one every 0.45 s, and another swarm every 6 s while you're within 160 m and its swarm is down to one. 65 health; the auto-gun does 25%. **Rockets lock onto pylons first** (within 90 m ahead): one rocket plus a little gun breaks one *before* it wakes up. Wrecking a pylon drops its wasps out of the sky. +15 XMR each |
| **Wasps** (`SwarmDrone`) | Small Ghost Drones (30 health): they circle the car 9–20 m out, beside and behind it, where the forward gun can't reach. Soon after arriving, then every 1.8–3.2 s, one flashes its eye for 0.45 s and dives for a 6-damage zap. **One steam blast clears a swarm** (35 damage; maxed radius 20 m). At most 14 in the air. No collision: they zap, they don't ram |
| **Ghost Drones** | The zone 1 charge droppers, 3 waves (2, 2, 3): red rings on the road |
| **Glass sheets** (`GlassSheet`) | Bright bluish patches every 80–130 m: no grip, the car slides like on oil (0.5 s after touching) |
| Rewards | 120 XMR + 40 (★★) / 80 (★★★); +15 per pylon broken; first win +200 (the favour). Stars: ★ reach the Vault · ★★ under 1:01 · ★★★ under 0:57 |
| **Lumen Vault** | The Neon Remnant's sealed data bunker in a hill of fused sand: a huge door with magenta edges, a holo-screen (_"THE BOARD IS IN SESSION"_), cooling towers. Trader **Liaison Oriel**, board liaison (a hologram). Makes **coolant** (35 here), wants **steam valves** (100). Favour: you crossed the Glass Road and the relay net went quiet. Then a coolant crate as tribute. No built road on yet, so its map shows the prototype way back |
| Rockets (all roads) | New: an enemy can be a **rocket priority** target (`Enemy.rocket_priority`): rockets lock onto the nearest one ahead within 90 m before the gun's target. Only the relay pylons use it so far |

**Balance (autopilot `tools/glass_road_test.gd`; `NO_SPECIAL=1` never fires the special; the bot fires 0.5 s after it's worth it, like a person):**

| Car | Result |
|---|---|
| Maxed + steam blast | 3/3 won, 3 stars (~56 s), 142–160 armour left of 160 |
| Maxed + rockets | 3/3 won, 3 stars, 142–160 left, 7 of 8 pylons broken |
| Maxed, **no special weapon** | 3/3 wrecked after 38–49 s |
| Everything level 2 + steam | 2/2 won, 2 stars, 98–116 left of 140 |
| Everything level 2 + rockets | won with 32 left of 140 |
| Everything level 1 + steam | won with 36 left of 120 |

This road is all about the special weapon: used well (steam when the swarm is round you, rockets at the pylons before they wake), it's the gentlest of the three for the maxed car; without it you don't get through. The bot's timing is better than a person's, so expect to lose more armour than this. If it's too easy in play: more wasps per swarm (`RelayPylon.SWARM`), a shorter relaunch (`RELAUNCH`) or tougher pylons.

Tuning on the way: the wasps first came at you from the front and the gun shot them all (now they launch as you pass, from behind); then one steam blast caught every swarm at once (now they come out one at a time and spread 9–20 m out); rockets never broke a pylon (they went for the nearest wasp, and the pylon's origin was on the ground: now pylons are rocket priority targets and their origin is mid-mast).

Not built yet (Chrome Scar, the Boilerback and zone 2 Heat have been built since, see below): the Slag Run and the Glass Road back to Holdfast, the new car and the recycling deal, zone 2 Heat, own sounds (the slag reuses the steam and charge sounds) and music.

## Decided (2026-12-06, round 3)
1. **The deal:** old car + 1,200 XMR + 6 crates (4 scrap plate, 2 coolant) after round 1. ✓
2. **Zone 2 Heat:** +1 each time you've visited all three towns, starting once you have the new car, up to 3. ✓ ("we need Heat so the game stays challenging")
3. **Racks on the new car:** 100 XMR each, as in zone 1, to start with. ✓

## Fourth slice built (2026-12-07): Chrome Scar
Lumen Vault → Rustcradle, one direction for now (`"built_one_way"`, like the others). It closes the triangle: Sunrise Gate → Holdfast → Lumen Vault → Rustcradle visits all three towns, so a first round is now drivable end to end (Rustcradle still has no built road on, so its map shows the prototype way back).

| Piece | What's built |
|---|---|
| **Chrome Scar** (≈ 2.55 km, ~67 s) | A robbery on the old corporate road: the custody road out of Lumen Vault → **the corporate road** (28 m wide, chrome lamp posts, holo-billboards) → **the Scar** (the highway torn open: scorched trench, fallen pillars, **wrecks on the road**) → the **Remnant custody checkpoint** (chrome towers, a magenta beam, 600 m before the end) → the run in to Rustcradle's gate (the same gate as the Slag Run's). Tests the **auto-gun**. Dusk: violet sky, dark road |
| **The Strongbox** (`Strongbox`) | The Remnant's armoured hauler, starts 60 m ahead, cruises at **32 m/s** (+1 m/s for every lock you break; 5 m/s slower when you're more than 80 m behind). The hauler itself can't be hurt. **Hull discharge:** ride within 10 m (along) and 7 m (across) of it and it charges for 0.9 s (blue crackle, *HULL CHARGING! BACK OFF!*), then 14 damage and a shove away; 3 s cooldown |
| **Chrome locks** (`ChromeLock`) | Four: two on the back doors, one on each flank (reach those from behind and off to that side). **360 health each**, the auto-gun does full damage, **steam and rockets only 25%** (new `Enemy.special_damage_factor`). All four off: the doors blow open and the hauler rolls to a stop at the roadside |
| **Sentinels** (`Sentinel`) | Remnant escort cars (80 health, gun 80%). They hold station 14–30 m **ahead of you**, 4–8 m to the side, right where the auto-gun points, so they eat into the time you spend on the locks. Their rear emitter glows for 0.9 s (*SENTINEL FIRING!*), then a burst of 3 bolts (3 damage each) at where you are: steer to dodge. Two ride with the strongbox; while it's sealed, 2 more come up from behind every 10 s (at most 3 at once) |
| Win / lose | Win: crack the strongbox, then reach Rustcradle. Lose: wrecked, the strongbox reaches the checkpoint, or you reach Rustcradle without cracking it |
| Loot | +100 XMR, and **up to 2 crates of coolant** (as many as fit), which Rustcradle wants (140) |
| Rewards | 120 XMR + 40 (★★) / 80 (★★★) + the loot; first arrival in Rustcradle +200 (its favour, if the Slag Run hasn't done it). Stars by when you crack it: ★ win · ★★ cracked under 0:42 · ★★★ under 0:35 |
| Rustcradle's favour | Arriving by Chrome Scar first, Gristle has his own line (towns can now have a favour line per road: `"favour_by_road"`) |

**Balance (autopilot `tools/chrome_scar_test.gd`; the bot sits 18–28 m behind the strongbox on the side of a flank lock that's still on, and jinks sideways when a Sentinel's emitter glows; `GUN=<n>` sets the auto-gun level):**

| Car | Result |
|---|---|
| Maxed + steam blast | 2/2 won, 2 stars, cracked at ~38 s (≈ 600 m before the checkpoint), 74–80 armour left of 160 |
| Maxed + rockets | won, 2 stars, cracked at 38 s, 97 left |
| Maxed, **auto-gun level 2** | won, 1 star, cracked at 45 s (380 m to spare) |
| Maxed, **auto-gun level 1** | won, 1 star, cracked at 48.5 s (258 m to spare) |
| Everything level 2 | won, 1 star, cracked at 47 s (300 m to spare) |
| Everything level 1 | lost: the strongbox reached the checkpoint with one lock left |

Tuning on the way: with 110-health locks the strongbox was cracked in 13 s and the checkpoint never mattered; then the Sentinels' bolts (4 damage, up to 4 of them, the bot not dodging) wrecked the level 2 car. Now the locks take most of the road at full gun, the Sentinels are fewer and a little gentler, and the checkpoint is 600 m before Rustcradle. 3 stars ask for under 35 s: the bot's best is 38 s, so it needs a person who keeps the gun on the locks (shoot the Sentinels when they block the line, stay off the hull). If it's too easy in play: tougher locks (`HEALTH["lock"]`), a faster hauler (`BOX_SPEED`) or the checkpoint earlier (`CHECKPOINT_BEFORE_END`).

## The Boilerback (built 2026-12-07)
Decided 2026-12-07: of the proposed extensions, **A (Spikes)** and **C (Boiler)** now, as MVP for zone 2; **B (spike drop**, a third special weapon that drops spike strips behind you) is Later.

| Piece | What's built |
|---|---|
| **The deal** | Rustcradle's workshop, at the top: *THE BOILERBACK · Gristle's deal*. Price: your old car + 1,200 XMR + 4 scrap plate + 2 coolant. Locked until all three zone 2 towns are visited (favours done); the card lists what's still missing. *RECYCLE MY CAR* needs two presses (*SURE? NO WAY BACK*, 3 s): it's one-way. Gristle's message, then the town rebuilds with the new workshop |
| **What you get** | Armour, engine, auto-gun and special weapon at **level 3** (the old car's maxed parts; a car that wasn't maxed gets them raised to 3), **fresh armour**, **Spikes 1** fitted, Boiler 0, racks 0 (**4 crates**). The rest of the cargo stays. Saved as `car_model` |
| **Upgrades** | The four old lines take **levels 4–6 at 400 / 800 / 1,500 XMR** (`"boilerback_prices"`). Armour +20, engine +2 m/s, gun +20% per level as before (220 armour, 42 m/s, +120% at level 6). **Special weapon levels 4–6 count half** (cooldown −6%, steam +1 m, rocket splash +0.5 m each): at full steps the cooldown would drop to 1.4 s. Racks 6 × 100 as before |
| **Spikes** (Boilerback only) | **1 ram plough** (fitted): ram damage ×1.5, half the ram damage to you, a ram counts from 5 m/s (was 8). **2 hub blades** (600): an enemy right beside you (within ~3 m of the car's side, same height) takes 20 damage, once per enemy every 0.5 s: bikes and buggies that ride up to swipe you get cut. **3 spiked plough** (1,000): ram damage ×2, and wrecks and spike strips on the road fly apart instead of hurting you. Any level: the Smelter takes 15 damage per spikes level when it swings into you |
| **Boiler** (Boilerback only) | Old Mother's boiler: **nitro lasts 20% longer per level** (250 / 500 / 900). The refill rate is unchanged |
| Exceptions | Chrome locks take only 25% from rams and hub blades (chrome), so riding along the strongbox's flank doesn't replace the gun |
| **Look** | The old buggy inside an iron frame (riveted side rails, a tail deck), Old Mother's brass boiler across the tail with copper pipes up to the stacks and a valve (pressure bands with the Boiler upgrade, a glowing gauge at level 3), and the spikes: a wide iron plough with 5 brass spikes, three-bladed hub spikes on every wheel at level 2, 7 longer spikes and two side horns at level 3. Old Mother's skull stays on the bonnet |
| Gristle | His line about "something meaner" goes once you have it; new ones: _"How's she biting? Bring her back when the blades go dull."_ |

**Balance (the zone 2 autopilots, new `CAR=boilerback`; `UPGRADES=start` = as Gristle hands it over):**

| Road | Old car maxed | Boilerback at the start | Boilerback maxed |
|---|---|---|---|
| The Spillway | won, 3★, 145 of 160 left | won, 2★, 137 of 160 | won, 3★ (44 s), 220 of 220 |
| The Slag Run | won, 2★, 56 of 160 | won, 2★, 93 of 160 (rams did 148 damage) | won, 3★ (50 s), 152 of 220, the Smelter 412 m behind |
| The Glass Road | won, 3★, 154 of 160 | won, 3★, 154 of 160 | won, 3★ (43 s), 214 of 220 |
| Chrome Scar | won, 2★, cracked at 38 s, 86 of 160 | won, 2★, cracked at 38 s, 71 of 160 | won, 3★, cracked at 29 s, 185 of 220 |

At the start the Boilerback drives like the maxed old car (with a ram that hurts); fully upgraded, zone 2 becomes easy, as decided ("not hard with the new car"). **Zone 2 Heat** (+1 per round of all three towns, from the new car on) is what keeps it challenging: built, see "Zone 2 Heat" below. The bot hardly uses the hub blades (it keeps away from enemies); a person who steers into flankers gets much more out of them.

Cost to max out the Boilerback: 4 lines × 2,700 + racks 600 + spikes 1,600 + boiler 1,650 ≈ **14,650 XMR**, about 10 rounds at ≈ 1,450 XMR a round.

## Zone 2 Heat (built)

Decided: Heat +1 each time you've been to **all three zone 2 towns** in the Boilerback (a **round**), up to 3. It only counts from the new car on; Rustcradle, where you take the deal, already counts towards the first round. Zone 1's Heat stays as it is.

| Zone 2 Heat | Name | Enemy health | Enemy damage | Rewards | Pace |
|---|---|---|---|---|---|
| 0 | New in town | ×1.0 | ×1.0 | ×1.0 | – |
| 1 | Talked about | ×1.15 | ×1.15 | ×1.25 | 1 |
| 2 | Rival | ×1.3 | ×1.3 | ×1.5 | 2 |
| 3 | Legend | ×1.45 | ×1.45 | ×1.75 | 3 |

**Pace**, per step: the Spillway's flood +2.5 m/s and +1 bike per wave · the Smelter +1.5 m/s (cruising and hunting) · the Strongbox +1 m/s · Glass Road swarms +2 wasps (and 2 more wasps allowed at once). In `TradeData.ZONE2_HEAT` and `PACE_*`.

In town: the road panel shows the Heat (name, what it does, the reward bonus) and which towns are still missing for the next one ("Heat 2 after Holdfast Dam and Lumen Vault."). The arrival message says when the Heat goes up. In the save-slot menu, a save in zone 2 shows its zone 2 Heat.

Balance (autopilot, `CAR=boilerback HEAT=<n> UPGRADES=start|<n>|max`; with a number the spikes are at n−2 and the boiler at n−3, roughly how a player buys):

| Road | Heat 1, as handed over | Heat 2, lines at 4 | Heat 3, lines at 5 | Heat 3, maxed | Heat 3, as handed over |
|---|---|---|---|---|---|
| The Spillway | won, 3★, 144 of 160 | won, 3★, 167 of 180, the flood catches up | won, 3★, 190 of 200, the flood catches up | won, 3★, 213 of 220 | won, 2★, 126 of 160 |
| The Slag Run | won, 2★, 110 of 160 | won, 3★, 135 of 180 | won, 3★, 84 of 200 | won, 3★, 105 of 220 | **lost**: wrecked at 41 s |
| The Glass Road | won, 3★, 153 of 160 | won, 3★, 149 of 180 | won, 3★, 165 of 200 | won, 3★, 211 of 220 | won, 3★, 73 of 160 |
| Chrome Scar | won, 1★, cracked at 46 s, 71 of 160 | won, 1★, cracked at 45 s, 92 of 180 | won, 1★, cracked at 44 s, 88 of 200 | won, 2★, cracked at 41 s, 113 of 220 | **lost**: one lock left |

So the Heat follows the car: a player who keeps upgrading always gets through, but at Heat 3 the Slag Run and Chrome Scar still cost about half the armour even maxed. Someone who doesn't upgrade loses the Slag Run and Chrome Scar at Heat 3. The Spillway and the Glass Road stay the gentler roads; their danger at Heat is the flood at the bumper and bigger swarms.

A round today: Rustcradle has no road out yet, so the round goes Rustcradle → (prototype road) Cinder Cross → Sunrise Gate → the Spillway → Holdfast Dam → the Glass Road → Lumen Vault → Chrome Scar → Rustcradle. A road out of Rustcradle (the Slag Run or Chrome Scar the other way) would make rounds shorter.

## Return roads (decided 2026-12-10)

Zone 2 was one-way: every route ended in Rustcradle, which had only the prototype way back to Cinder Cross. Decided: **all three roads get their other direction, each with its own twist**, one at a time, Rustcradle's road out first:

| Road back | Twist | Status |
|---|---|---|
| **The Smelter's Grudge** (Slag Run, Rustcradle → Holdfast) | The Smelter hunts you from behind and lobs slag onto your line | **built** |
| **The Custody Run** (Chrome Scar, Rustcradle → Lumen Vault) | Escort the Remnant's hauler to the Vault against clan raiders | **built** |
| **The Lockdown** (Glass Road, Lumen Vault → Holdfast) | The pylons wake behind you as you flee | **built** |

A map road can now have its own mission for the way back: a `"back"` entry in `TradeData.MAP_ROADS` (name, scene, tests, desc). `TradeData.map_road_info(id, from)` gives the road as driven from a pin, and best stars are kept per direction (`"slag_run"` / `"slag_run_back"`). On the map, a road with both directions built has no arrow.

### The Smelter's Grudge (built)

| | |
|---|---|
| Road | The Slag Run's track the other way round (≈ 2.6 km): out of Rustcradle's gate → the camp run → the old foundry (gantries pour slag) → the vents (geysers) → the slag field → the road up to **Holdfast Dam** (the dam wall from the Spillway). `MissionSlagRunBack` extends `MissionSlagRun` |
| The twist | You're the hunted. The Smelter waits at the gate and rolls out **1.5 s** after GO, already at hunting speed. It hunts **1 m/s faster** than on the way out, catches you when the slag and the buggies slow you down, and swings into you alongside. From **15–140 m behind** it **lobs slag** onto your line every 4.5 s (an orange ring, 1.5 s fuse, 4 m, 14 damage; "SLAG INCOMING!") |
| Win / lose | Win: reach Holdfast Dam. Lose: wrecked, or the Smelter passes you and gets there first. Wrecking it pays +150 |
| Rewards | 130 XMR + 40 (★★) / 80 (★★★), +150 for wrecking the Smelter. No favour (Holdfast's is the Spillway's). Stars by time: ★★ under 1:06, ★★★ under 1:01 |
| Test | `BACK=1` on `tools/slag_run_test.gd` |

Balance (autopilot, `BACK=1`):

| Car | Result |
|---|---|
| Boilerback as handed over, Heat 0 (4 seeds) | won 4 of 4, 2–3★, 67–85 of 160 left |
| Boilerback as handed over, Heat 1 (4 seeds) | won 4 of 4, 2–3★, 40–148 of 160 |
| Lines at 4, Heat 2 (2 seeds) | won, 3★, 69–118 of 180 |
| Lines at 5, Heat 3 (2 seeds) | won, 3★, 108–116 of 200 |
| Maxed, Heat 3 (2 seeds) | won, 3★, 104–152 of 220 |
| As handed over, Heat 3 (2 seeds) | **lost** both (wrecked) |

With a 3 m/s faster hunt the Smelter passed the bot and blocked it to the dam in 5 of 6 runs at Heat 0–1; with no extra speed it never got within lobbing range. The bot dodges almost every lob (one hit in 16 runs); a person will take more of them.

### The Custody Run (built)

| | |
|---|---|
| Road | Chrome Scar's track the other way round (≈ 2.55 km): out of Rustcradle's gate → the camp run → the Remnant checkpoint → the Scar (wrecks) → the corporate road → the custody road up to **Lumen Vault** (the Vault door from the Glass Road). `MissionChromeScarBack` extends `MissionChromeScar` |
| The twist | The board hires the driver who robbed it. The Remnant's hauler (the Strongbox in escort mode: no locks, no arc at you, a **400** hull) waits 15 m past the checkpoint and rolls for the Vault at **25 m/s** once you're within 45 m. It slows down if you fall more than 50 m behind |
| Enemies | **Clan cutters** (`ClanCutter`, a siphon raider in clan paint with a torch): come up from behind, clamp onto the hauler's flank and burn **11 hull/s** (× Heat damage). A hard hit (a ram, the steam blast) knocks one off; the auto-gun wears it down (100 hp, gun × 0.6). **Clan buggies** flank and swipe you. 8 waves by how far the hauler has come, 16 cutters; at Heat N the last N cutter waves bring one more |
| Win / lose | Win: the hauler reaches Lumen Vault. Lose: the hauler is burnt out, or you're wrecked |
| Rewards | 120 XMR + 40 (★★) / 80 (★★★) + the board's fee: 60 + 120 × the hull left. No favour (Lumen Vault's is the Glass Road's). Stars by the hull on arrival: ★★ above 50%, ★★★ above 80% |
| Test | `BACK=1` on `tools/chrome_scar_test.gd` |

Balance (autopilot, `BACK=1`, the bot sits behind the hauler and rams clamped cutters off):

| Car | Result |
|---|---|
| Boilerback as handed over, Heat 0 (3 seeds) | won 3 of 3, 2★, hull 74–77%, 106–120 of 160 left |
| … Heat 1 | won, 2★, hull 55% |
| … Heat 2 | won, 1★, hull 42% |
| … Heat 3 | won, 2★, hull 57% |

The bot is never far from the hauler and rams each cutter off within a second or two; a person will let them burn longer, so ★★★ takes real work even at Heat 0.

### The Lockdown (built)

| | |
|---|---|
| Road | The Glass Road's track the other way round (≈ 2.45 km): out of **Lumen Vault**'s door → the chrome ruins → the relay field → the glass plain → the company fence → **Holdfast Dam**. `MissionGlassRoadBack` extends `MissionGlassRoad` |
| The twist | As you roll out, the relay net locks down. A **magenta pulse** leaves the Vault door 2.5 s after GO and sweeps up the road at **33 m/s** (+1 per Heat pace step), just under the Boilerback's top speed without nitro. The net is faster than any car: more than **50 m** behind you, it surges at your speed + 6. Pylons sleep until the pulse passes them; then they send their swarms (2 wasps bigger) after you for **400 m**. So the wasps come from behind, and every second you lose (glass, a crash, a bad line) brings the pulse closer |
| Caught | Behind the pulse front the net zaps you: **9 per second** (× Heat damage) until you're ahead of it again ("THE NET HAS YOU!"). While it has you, the front slows to **20 m/s**, so you can break out: a 4 s stall costs about 7 s in the net and 60–70 armour |
| Seeing it | The pulse is behind the camera, so the screen's bottom edge glows magenta from 60 m behind, stronger and throbbing faster as it closes; caught, the glow climbs the sides too (`Mission.hud_edge_glow()`, drawn by `MissionHud`) |
| Win / lose | Win: reach Holdfast Dam. Lose: wrecked |
| Rewards | 120 XMR + 40 (★★) / 80 (★★★) + 15 per pylon broken. No favour (Lumen Vault's is the way out's). Stars by time: ★★ under 1:03, ★★★ under 0:58 |
| Test | `BACK=1` on `tools/glass_road_test.gd` (prints how long the pulse had you); `STALL=<s>` brakes for 4 s to get caught |

Balance (autopilot, `BACK=1`):

| Car | Result |
|---|---|
| Boilerback as handed over, Heat 0 (3 seeds) | won 3 of 3, 3★, 148–160 of 160 left |
| … Heat 1 | won, 3★, 160 of 160 |
| … Heat 2 | won, 3★, 121 |
| … Heat 3 (2 seeds) | won, 3★, 64–82 |
| Lines at 5, Heat 3 | won, 3★ in 0:47, untouched |
| As handed over, no nitro, Heat 0 / Heat 2 | won, 1★, 136 / **12** of 160 left; the pulse never caught it, 50 m behind all the way |

The bot drives a clean line and never loses the time a person does on the glass, so it never got caught with nitro either. With a 40 m/s pulse it was wrecked the moment it drove without nitro (caught for 17 s); the pulse now sits just under the no-nitro top speed, so a clean drive without nitro still works.

All three roads between the zone 2 towns now run both ways: from every town you can drive to either of the other two (only the road in from Sunrise Gate stays one-way).

With a road out of Rustcradle, its map no longer shows the prototype way back. A round is now Holdfast → Lumen Vault → Rustcradle → Holdfast.

## The Road Home (built 2026-12-18)

Decided 2026-12-18: the way back to zone 1 is a road of its own, with **Hinge's return** as its story. Hinge survived Gearjaw, rebuilt Old Mother's coal tender as a war rig (**the Tender**) and wants her boiler back. It's in your Boilerback.

| | |
|---|---|
| Road | **Holdfast Dam → Cinder Cross**, one-way (`MAP_ROADS["road_home"]`). Tests: **nitro** |
| Open | Only in the **Boilerback** (`"needs": "boilerback"`, `GameState.map_road_open`). In the old car the map shows it as LOCKED with Gristle's rumour |
| Track (≈ 3.6 km) | The dam road (concrete) → the **river bank** beside the refilled Spillway (mud patches, flood wrecks, the old town's top floors) → the **gorge** past the blown weir → **the Sunrise Gate** → the **Iron Mile** (48 m wide, sleepers, telegraph poles, Old Mother's wreck) → **Gearjaw's back gate**, still broken open |
| Hinge | The Tender waits beside the road just past the Sunrise Gate and pulls out behind you. It hunts like the Smelter (3 m/s faster) and swings into you alongside. Its **harpoon** aims for 1.2 s (red line), then fires at where you'll be: change lanes and it misses; hooked, it reels you back until 0.5 s of nitro breaks the line (or 5 s pass) |
| Others | Mudlark bikes on the bank, Hinge's riders on the Iron Mile (2 waves each) |
| Win / lose | Win: through the back gate. Lose: wrecked, or Hinge gets there first and shuts the gate |
| XMR | 150 per win, stars +40 / +80, **first trip home +250**, **wrecking the Tender +200** (Hinge bails out: _"This isn't over!"_) |
| Stars | ★ win · ★★ under 1:30 · ★★★ under 1:22 |
| Map | A **Cinder Cross** pin west of the gate's wall (replaces the arrow); the road curves from the dam through the gate to it |
| Arriving | Back in zone 1 (zone 1 Heat, tributes as the Gearbreaker); Ma Tallow has a line. East again: the EAST ROAD tab, through the Sunrise Gate |

Balance (autopilot `tools/road_home_test.gd`):

| Car | Result |
|---|---|
| Boilerback as handed over, Heat 0 (seeds 1, 2) | won both, 2★ in 1:24, 136–148 of 160 left; hooked 4 times, broke free each time; Hinge 30 m behind at the gate |
| … rockets | won, 2★; the Tender at 1,127 of 1,200 (the gun only shoots ahead, and Hinge stays behind you) |
| … no nitro | **lost**: Hinge passed it and reached the gate first |
| Everything maxed, Heat 3 | won, 3★ in 1:05, untouched; Hinge 145 m behind |

Wrecking the Tender is a bonus for a driver who lets Hinge come alongside on purpose: the auto-gun only shoots ahead.

Still open: what Hinge does next. (Fetch jobs: built, see "Orders from the west".)

## Orders from the west (built 2026-12-18)

The "back to zone 1 for a reason" direction, built on the job boards: the zone 2 towns order goods only zone 1 makes, and you fetch them over the Road Home.

| | |
|---|---|
| Where | The **JOBS** tab of each zone 2 town, under its road jobs: **ORDERS FROM THE WEST**, 2 posted at a time |
| Who | Only in the **Boilerback** (the Road Home is the way west). In the old car the trader says to come back in it |
| One at a time | One order, besides the one road job. TAKE ORDER, SWAP, DROP. It stays taken until handed over or dropped |
| Handing over | **Automatically on arrival** in the order's town with enough crates aboard (the arrival message says ORDER DELIVERED), or with **HAND OVER** on the JOBS tab. Too few crates: nothing is taken and the order stays |
| Showing | Your order sits at the top of the JOBS tab **in every town** (with where the good is cheapest and how many crates are aboard) and in the road panel |
| Board | Delivered orders leave the board; once all of a town's are delivered, they come back |

| Order | Town | Crates | Reward |
|---|---|---|---|
| Sump City's sealed water | Holdfast Dam (Pell) | 4 water | 420 |
| Ma Tallow's jerky for the sluice crews | Holdfast Dam | 4 jerky | 320 |
| The board's chips from Static Mile | Lumen Vault (Oriel) | 4 glowchips | 520 |
| Clean water for the coolant plant | Lumen Vault | 3 water | 380 |
| Cactus jerky for the clans | Rustcradle (Gristle) | 4 jerky | 320 |
| Static Mile chips for the welding rigs | Rustcradle | 3 glowchips | 460 |

The crates cost 45–100 XMR where they're made, and sell for at most twice that in zone 1. An order pays 3–5 times as much, on top of the roads driven, for a trip of about four roads: the Road Home, a zone 1 road to the right town, Gearjaw's EAST ROAD through the Sunrise Gate and the Spillway. The towns past Holdfast need one zone 2 road more. Not scaled by Heat.

## Hinge's grudge (built 2026-12-20)

Decided 2026-12-19: Hinge's story goes on in steps, starting with a grudge on the Road Home (step A of the arc in "What Hinge does next": A grudge → a hint of a stolen pump engine → Mother's Last Run).

**It goes up each time you win the Road Home**, not only when you wreck the Tender. The proposal said "when you wreck it", but the autopilot never wrecks it: the auto-gun only shoots ahead, and Hinge stays behind you. Beating him home is what every player does, so that's what makes him angrier. Up to grudge 3; it's saved.

| Grudge | The Tender | New | Hinge, as he pulls out |
|---|---|---|---|
| 0 | the Tender | the harpoon | _"That's my boiler you're wearing, Gearbreaker!"_ |
| 1 | Mk II | a **coal mortar** sunk in the bunker: from 15–120 m behind you it lobs burning coal where you'll be (orange ring, 1.6 s, 12 damage; steer out), every 5 s | _"Mk II, Gearbreaker! Got a little something for you in the coal!"_ |
| 2 | Mk III | grey **armour plates** off Gearjaw's gate (health ×1.25) and a **quicker harpoon** (aims 1.0 s, reloads in 4.5 s instead of 1.2 / 6) | _"New plates, new hook! Mother's coming home today!"_ |
| 3 | Mk IV | **outriders**: 3 Rustborn bikes pull out with him; war banners on the cab | _"Ride, boys! Whoever brings me that boiler keeps the car!"_ |

- **Pay:** +50 XMR per grudge level on every win.
- **Shown:** the HUD bar names the Mk. The map panel says the grudge and what's new. When it goes up, the arrival message in Cinder Cross says what's coming next time, and Ma Tallow comments.

Balance (autopilot `GRUDGE=<n>`, Boilerback as handed over, Heat 0):

| Grudge | Result |
|---|---|
| 0, 1, 2 | won, 2★ in 1:24, 131–150 of 160 left. The bot steers out of every coal ring (a person won't always) |
| 3 (seeds 1, 2) | lost 1 of 2: in seed 1 the outriders and Hinge's swing wore it down to 68, and he got to the gate first. Won the other |
| 3, everything maxed, Heat 3 | won, 3★ in 1:05, untouched |

Next in the arc: at grudge 3, word of a stolen Covenant pump engine (the hint of Mother's Last Run).
