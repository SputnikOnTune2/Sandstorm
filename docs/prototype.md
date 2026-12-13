# Prototype 1 – Driving & Combat Feel

_Tag: MVP spike. Started 2026-12-03. Engine: Godot 4.4._

## Goal
Find out whether driving and shooting **feel good on a phone** before building Mission 1. This is a test ground, not a mission.

## What's in it
| Feature | How it works |
|---|---|
| Arcade car | "Sphere car": an invisible rolling ball does the physics, and the car body follows it and turns with the steering. Forgiving and easy to tune |
| Touch controls | Left half: a floating joystick (put your thumb down anywhere; left/right steers, up = gas, down = brake / reverse). Right side: BOOST and STEAM. All buttons are well over 48 px |
| Chase camera | Third-person, behind the car. The field of view widens while boosting |
| Auto-gun | Fires at the nearest enemy inside a 35° cone ahead, within 60 m |
| Boost | A meter that drains while boosting and refills on its own |
| Ramming | Hitting an enemy at over 8 m/s damages it. You take a little damage too |
| Special: steam blast | Damages everything within 14 m. 6 s cooldown |
| Targets | 6 Rustborn raider bikes driving loops, plus 8 barrel stacks. They respawn after 5 s and give scrap |
| Test arena | Walled desert, 300 × 300 m, with rocks, 3 ramps, a water tower and a neon sign |
| HUD | Armour, boost, speed, scrap, FPS. "WRECKED → tap to restart" |

Everything is built in code (`scripts/`), with no imported assets, so it's easy to read and change.

## How to run
1. Install **Godot 4.4** (standard build, not .NET).
2. In Godot: *Import* → choose `project.godot` in this repo → *Run* (F5). The menu offers Mission 1 and the test arena.
3. Desktop keys (also on a Mac): WASD or arrows to drive, Shift/Space to boost, E for steam blast, R to restart. Clicking the on-screen buttons with the mouse also works.

### On a Mac
1. Download **Godot 4.4.1** for macOS (standard, not .NET) from the [Godot download archive](https://godotengine.org/download/archive/4.4.1-stable/). Unzip it and move `Godot.app` to *Applications*.
2. Get the project:
   ```
   git clone https://github.com/SputnikOnTune2/Sandstorm.git
   cd Sandstorm
   ```
   (Until PR #1 is merged, also run `git checkout ccr-d3f6205f-trknxl`.)
3. Open Godot → *Import* → choose `Sandstorm/project.godot` → *Import & Edit* → press **⌘B** (or the ▶ button) to run.
   Or from the terminal, in the `Sandstorm` folder: `/Applications/Godot.app/Contents/MacOS/Godot --path .`
4. Smoke test on the Mac:
   ```
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 -s tools/smoke_test.gd
   ```

### On an iPhone
Exporting to iOS needs a Mac with **Xcode** and an Apple developer account (a free account works for your own device). In Godot: *Editor → Manage Export Templates* → download; then *Project → Export* → add an **iOS** preset → export the Xcode project, open it in Xcode, and run it on the connected iPhone.

### On an Android phone
1. In Godot: *Editor → Manage Export Templates* → download the templates.
2. Set up the Android SDK path in *Editor Settings → Export → Android*.
3. *Project → Export* → add an **Android** preset → *Export Project* (APK), or use one-click deploy over USB.

## Tuning knobs
All of these are `@export` values, so they can be changed in the code or in the Inspector while the game runs (Remote tree):

| File | Value | Default | Effect |
|---|---|---|---|
| `car.gd` | `accel` / `drag` | 55 / 1.5 | Top speed ≈ 30 m/s (108 km/h), reached in about 3 s (measured) |
| `car.gd` | `boost_accel` | 90 | Boost top speed ≈ 48 m/s (measured) |
| `car.gd` | `grip` | 6 | Higher = less drift |
| `car.gd` | `steer_speed` | 2.4 | Turn rate |
| `car_weapons.gd` | `gun_cone_deg`, `gun_range` | 35°, 60 m | How easily the gun locks on |
| `car_weapons.gd` | `fire_interval`, `gun_damage` | 0.12 s, 3 | ≈ 25 damage/s. A bike (30 HP) goes down in about 1.2 s |
| `car_weapons.gd` | `special_cooldown`, `special_radius` | 6 s, 14 m | Steam blast |

## Automated smoke test
Checks driving, steering, boost, the steam blast, the auto-gun killing targets and wrecking, with no window:

```
godot --headless --path . --fixed-fps 60 -s tools/smoke_test.gd
```

Exit code 0 = pass. It can't judge the *feel*; that needs the phone checklist below.

## Playtest checklist (on a real phone)
- [ ] Holds 60 FPS (at least 30) on a mid-range phone
- [ ] Steering with the left thumb feels precise, not twitchy
- [ ] The buttons are reachable without looking
- [ ] The auto-gun locks on to what the player expects
- [ ] Ramming feels powerful
- [ ] Boost feels fast; the FOV kick is noticeable but not nauseating
- [ ] Ramps and jumps land forgivingly

If the feel is clearly wrong after tuning, revisit the engine choice (runner-up: Unity 6) while it's still cheap.

## Not in this prototype
Enemies that shoot back, mission flow, convoy, track, scrap economy, sound, real art.
