# Mission 1 – "Chase the Rustborn Convoy" (build notes)

_Tag: MVP. First playable build 2026-12-03. Design: see `docs/gdd.md`._

## How to play it
Run the project. The menu offers **Mission 1** and the **Test arena**.
Esc (or the II button, top right) pauses: resume, restart the road, or back to town; R restarts.

## What's built
| Part | Details |
|---|---|
| Track (≈ 3.8 km) | Canyon (tall cliffs) → dry riverbed (low banks, a U-bend) → ruined highway (concrete barriers, centre stripes) → Rustborn fortress gate |
| Shortcut | The walls of the riverbed U-bend are open between its two legs. Cutting across saves about 500 m |
| Convoy | Cargo truck at the front, two escort trucks behind it. 20 m/s, rear escort starts 400 m ahead |
| Raider bikes | 4 bikes. From 6 s in, one drops back every 3 s. They weave past you (harder to shoot: the gun does 50%), then ride **beside** you, outside the auto-gun's forward cone, and lunge in ("swipe": 6 damage and a sideways shove). Counters: ram them sideways (any light bump counts, ×3 damage), the steam blast (kills one outright), or brake so they overshoot into the gun |
| Escort trucks | Rear turret: glows for 1.2 s (wind-up), then a 3-shot burst aimed where you *are* (steer sideways to dodge). They drop wrecks, spike strips and oil slicks when you're close behind |
| Cargo truck | Harpoon: red aim line for 1.2 s, then the hook flies. If it hits, it drags you and drains armour until you **boost for 0.5 s** |
| Win / lose | Win: cargo truck destroyed. Lose: it reaches the gate, or your car is wrecked. Restart = whole mission |
| Staying on track | Walls block the car up to 8 m high, even where the visible barrier is low. Hitting a bike or truck can't launch the car upwards. If you still end up off the road for 1.5 s (outside the shortcut), you're put back on the track with some speed ("Back on track") |
| Stars | ★ win · ★★ + all escorts (bikes and both escort trucks) · ★★★ + under 1:30 |
| HUD | Distance bar (you, convoy, gate), timer, attack warnings, red hit flash, result screen with RETRY / MENU |

## Balance values (first pass, from autopilot runs)
All are constants or `@export` values and easy to change.

| Value | Where | Now |
|---|---|---|
| Convoy speed / head start | `mission1.gd` | 20 m/s / 400 m |
| Health: bike / escort / cargo | `mission1.gd` | 30 / 250 / 400 |
| Auto-gun vs trucks | `mission1.gd` `TRUCK_GUN_DAMAGE_FACTOR` | 50% (trucks are armoured, so ramming matters) |
| Turret | `convoy_truck.gd` | 1.2 s wind-up, 3 shots × 3 damage, every 3.5–5.5 s |
| Harpoon | `convoy_truck.gd` | 40 m range, 5 armour/s while hooked, break free with 0.5 s of boost |
| Obstacles | `obstacle.gd` | Spikes 8, wreck 8 (only when hit fast), oil = 1.6 s with little grip |
| Bikes | `raider_bike.gd`, `mission1.gd` | 35 health, gun 50%, rams ×3 from 3 m/s. Swipe: 6 damage + shove, every 2.5–4 s per bike |
| Steam blast | `car_weapons.gd` | 35 damage within 14 m, 5 s cooldown |
| Ramming self-damage | `car.gd` | 0.15 per m/s of relative speed |
| 3-star time | `mission1.gd` `TARGET_TIME` | 1:30 (placeholder) |
| Scrap / XMR bonus | `mission1.gd` | Bike 5, escort 20, cargo 40 · +50 XMR under 1:30 (placeholders) |

Autopilot results with these values (8 seeds): **5 wins, 3 losses**. A win takes about 70–75 s, and the bot finishes with 8–28 armour.
Turret bolts are the biggest damage source (27–48 per run); bikes do 0–6.
The bot dodges wind-ups and steers around obstacles, but it doesn't side-ram bikes. A player should do somewhat better.

## Autopilot test
```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 -s tools/mission_test.gd
```
A simple bot chases the rear-most truck, rams with boost, dodges wind-ups, steers around obstacles, uses the steam blast (on bikes too) and breaks free from the harpoon. It prints a timeline, the result and the **damage taken per source**. A run takes about 5 seconds.
Try other seeds with `SEED=3`. `BOT_SKILL=0.3` gives a sloppy driver who doesn't dodge.

**Screenshots** (also on Linux without a screen):
```
SCREENSHOTS=/some/folder xvfb-run -a -s "-screen 0 1440x900x24" godot --rendering-driver opengl3 --resolution 1440x900 --path . -s tools/mission_test.gd
```
This saves a picture every 10 s and one of the result screen, which is handy for checking HUD layout at different screen sizes.

## In the trade loop
Mission 1 is the road from Cinder Cross to Sump City. It starts with the armour and cargo from the town screen; cargo crates sit on the back of the car, and one breaks for every 40 damage (banner: "A crate of … broke!"). Win: "ON TO SUMP CITY" saves the arrival (scrap, XMR bonus, armour, remaining cargo). Lose: RETRY or BACK TO TOWN, both with the cargo and armour you set off with.

## Known gaps
- No real art yet (code-built placeholder shapes). Sound: see [`audio/SOURCES.md`](../audio/SOURCES.md).
- Bikes and trucks pass through each other, and the bikes ignore the walls (they follow the track).
