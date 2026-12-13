class_name MissionGearjaw
extends Mission
## Mission 4 – "Breaking Gearjaw" (see docs/gearjaw.md). A side road from
## Cinder Cross through the Rustborn fortress and back. Fixed difficulty (no
## Heat), meant for an almost maxed car. Three parts, each testing one upgrade:
## 1. The Killing Floor (armour): wall mortars, bike swarms, wreck fields, and
##    the outer gate that shuts GATE_CLOSE_TIME s after the start.
## 2. The Furnace Gate (engine): a narrow road, a smoke wall chasing you, flame gates.
## 3. Old Mother (firepower): Hinge's land-train (flak car, hook car, locomotive)
##    racing to the Sunrise Gate. The locomotive is shielded until both cars are wrecked.
## Win: Old Mother wrecked, then through the Sunrise Gate. Lose: car wrecked,
## locked out by the outer gate, or Old Mother reaches the Sunrise Gate.
## Stars: ★ through · ★★ also every wall mortar destroyed · ★★★ also under TARGET_TIME.

const NARROW_HALF := 8.0              ## The fortress road is 16 m wide (machinery along the walls).
const GATE_CLOSE_TIME := 60.0         ## Seconds after GO until the outer gate is shut.
const GATE_LOWER_TIME := 15.0         ## …it visibly lowers during the last seconds.
const SMOKE_START_GAP := 60.0
const SMOKE_SPEED_START := 31.5
const SMOKE_SPEED_END := 37.5
const SMOKE_RAMP_TIME := 15.0
const SMOKE_CATCHUP_GAP := 110.0
const SMOKE_CATCHUP_PER_M := 0.08
const SMOKE_CATCHUP_MAX := 10.0
const SMOKE_DAMAGE_PER_SEC := 10.0
## While you're inside, the smoke front slows to this share of its speed, so a
## caught car can drive back out (it costs armour, but it isn't a death trap).
const SMOKE_SLOW_INSIDE := 0.8
## The Iron Mile is twice as wide as a normal road (decided 2026-12-06).
const IRON_MILE_WIDTH := Track.WIDTH * 2.0
const TRAIN_HEAD_START := 180.0       ## Old Mother waits this far past the back gate.
const TRAIN_SPEED := 28.0
const TRAIN_SPEED_ALONE := 32.0
const ARRIVE_MARGIN := 30.0
const TRAIN_ARRIVE_MARGIN := 45.0
const TARGET_TIME := 165.0   ## 2:45 (the Iron Mile is 20% longer since 2026-12-06)
const FIRST_WIN_XMR := 600
const REPEAT_WIN_XMR := 150
const HEALTH := {"bike": 35.0, "mortar": 80.0, "flak": 500.0, "hook": 500.0, "old_mother": 1000.0}
const SCRAP := {"bike": 5, "mortar": 10, "flak": 30, "hook": 30, "old_mother": 80}
const TRAIN_GUN_DAMAGE_FACTOR := 0.25
const BIKE_GUN_DAMAGE_FACTOR := 0.5
## Killing Floor: mortars [track m, side], bike waves (player progress), wreck fields [track m, side].
const MORTARS := [[260.0, -1.0], [470.0, 1.0], [680.0, -1.0], [880.0, 1.0], [1080.0, -1.0], [1270.0, 1.0]]
const BIKE_WAVES := [150.0, 560.0, 960.0]
const WRECK_FIELDS := [[720.0, -1.0], [1160.0, 1.0]]
## Furnace Gate: flame gates [metres after the outer gate, phase].
const FLAME_GATES := [[170.0, 0.0], [360.0, 1.2], [540.0, 2.4], [740.0, 0.6], [930.0, 1.8]]
const SMOKE := Color(0.13, 0.11, 0.1)

enum Part { KILLING_FLOOR, FURNACE_GATE, OLD_MOTHER }

var part: int = Part.KILLING_FLOOR
var outer_gate_s: float = 0.0
var back_gate_s: float = 0.0
var mortars: Array[WallMortar] = []
var bikes: Array[RaiderBike] = []
var flame_gates: Array[FlameGate] = []
var old_mother: OldMother
var flak_car: ConvoyTruck
var hook_car: ConvoyTruck
var smoke_progress: float = -1.0e9
var in_smoke: bool = false
var gate_closed: bool = false
var train_started: bool = false

var _next_bike_wave: int = 0
var _gate_doors: Node3D
var _gate_body: CollisionShape3D
var _smoke_wall: Node3D
var _smoke_layers: Array[MeshInstance3D] = []
var _smoke_time: float = 0.0
var _base_fog_density: float = 0.006
var _base_fog_color: Color
var _smoke_done: bool = false


func _init() -> void:
	uses_heat = false     # Gearjaw's difficulty is fixed.


func _build_level() -> void:
	_build_track()
	World.add_ground(self, Vector3(150, 0, -2700), 6400.0)
	outer_gate_s = float(track.sections[0]["end"])
	back_gate_s = float(track.sections[1]["end"])
	_decorate()
	_build_outer_gate()
	_build_back_gate()
	_build_sunrise_gate()
	_build_fortress_machinery()
	_build_smoke_wall()
	_base_fog_density = environment.fog_density
	_base_fog_color = environment.fog_light_color
	music = "convoy"


func _go_text() -> String:
	return "GO! Through Gearjaw!"


# --- Running -------------------------------------------------------------------

func _update_running(delta: float) -> void:
	var s := player_progress()
	match part:
		Part.KILLING_FLOOR:
			_bike_waves(s)
			_update_outer_gate()
			if s > outer_gate_s + 10.0:
				part = Part.FURNACE_GATE
				smoke_progress = outer_gate_s - SMOKE_START_GAP
				_smoke_time = 0.0
				_shut_outer_gate()
				_lock_out_bikes()
				banner.emit("THE FURNACES ARE VENTING! DRIVE!", Color(1.0, 0.5, 0.15))
			elif gate_closed:
				_finish(false, "The outer gate shut. You're locked out of Gearjaw.")
				return
		Part.FURNACE_GATE:
			if s > back_gate_s + 10.0:
				part = Part.OLD_MOTHER
				_start_train()
	_update_smoke(delta, s)
	if train_started:
		_update_train()
		if old_mother.is_alive() and old_mother.progress >= track.length - TRAIN_ARRIVE_MARGIN:
			_finish(false, "Old Mother reached the Sunrise Gate. The road east is shut.")
			return
	if not old_mother.is_alive() and s >= track.length - ARRIVE_MARGIN:
		_finish(true, "You broke Gearjaw! The road east is open.")


func _bike_waves(s: float) -> void:
	if _next_bike_wave >= BIKE_WAVES.size() or s < float(BIKE_WAVES[_next_bike_wave]):
		return
	_next_bike_wave += 1
	for lane: float in [-6.0, 0.0, 6.0]:
		var bike := _make_bike(s + 55.0 + absf(lane), lane, 24.0, HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR)
		bike.active = true
		bike.release()
		bikes.append(bike)
	banner.emit("Raider bikes out of the side tunnels!", Art.RUSTBORN_RED.lightened(0.3))


## The outer gate lowers during the last GATE_LOWER_TIME s, then it's shut.
func _update_outer_gate() -> void:
	var left := GATE_CLOSE_TIME - elapsed
	var shut := clampf(1.0 - left / GATE_LOWER_TIME, 0.0, 1.0)
	_gate_doors.position.y = lerpf(12.0, 5.0, shut)
	if left <= 0.0 and not gate_closed:
		_shut_outer_gate()


func _shut_outer_gate() -> void:
	gate_closed = true
	_gate_doors.position.y = 5.0
	_gate_body.disabled = false
	Sfx.play("explosion_big", track.point_at(outer_gate_s), -6.0, 0.6)


## The gate slams shut behind you: bikes still riding are locked out (they're the
## Killing Floor's threat, not the fortress's).
func _lock_out_bikes() -> void:
	for b in bikes:
		if b.is_alive():
			b.queue_free()
	bikes.clear()


func gate_time_left() -> float:
	return maxf(GATE_CLOSE_TIME - elapsed, 0.0)


## The smoke wall chases you through the fortress and stops at the back gate.
func _update_smoke(delta: float, s: float) -> void:
	if part == Part.KILLING_FLOOR or _smoke_done:
		return
	_smoke_time += delta
	var speed := lerpf(SMOKE_SPEED_START, SMOKE_SPEED_END, clampf(_smoke_time / SMOKE_RAMP_TIME, 0.0, 1.0))
	speed += clampf((smoke_gap() - SMOKE_CATCHUP_GAP) * SMOKE_CATCHUP_PER_M, 0.0, SMOKE_CATCHUP_MAX)
	if in_smoke:
		speed *= SMOKE_SLOW_INSIDE
	smoke_progress = minf(smoke_progress + speed * delta, back_gate_s)
	_smoke_wall.visible = true
	_smoke_wall.global_transform = track.transform_at(smoke_progress, 0.0, 0.0)
	in_smoke = s < smoke_progress
	var closeness := clampf(1.0 - smoke_gap() / 120.0, 0.0, 1.0)
	if s > back_gate_s + 120.0:
		# Out on the Iron Mile: the smoke stays in the fortress.
		_smoke_done = true
		_smoke_wall.visible = false
		in_smoke = false
		environment.fog_density = _base_fog_density
		environment.fog_light_color = _base_fog_color
		return
	environment.fog_density = 0.05 if in_smoke else lerpf(_base_fog_density, 0.016, closeness * closeness)
	environment.fog_light_color = _base_fog_color.lerp(SMOKE, closeness)
	for layer in _smoke_layers:
		layer.visible = not in_smoke
	if in_smoke:
		car.take_damage(SMOKE_DAMAGE_PER_SEC * delta, "smoke")


func smoke_gap() -> float:
	return player_progress() - smoke_progress


func _start_train() -> void:
	train_started = true
	for truck in [flak_car, hook_car]:
		truck.active = true
	old_mother.active = true
	banner.emit("OLD MOTHER PULLS OUT! WRECK HER CARS!", Art.RUSTBORN_RED.lightened(0.35))
	Sfx.play("ui_go", old_mother.global_position)


## The cars ride coupled behind the locomotive; it's shielded until both are wrecked.
func _update_train() -> void:
	var cars_left := 0
	for pair in [[hook_car, 15.0], [flak_car, 29.0]]:
		var truck: ConvoyTruck = pair[0]
		if truck.is_alive():
			cars_left += 1
			truck.progress = old_mother.progress - float(pair[1])
			truck.speed = old_mother.speed
	var was_shielded := old_mother.shielded
	old_mother.shielded = cars_left > 0
	old_mother.speed = TRAIN_SPEED if cars_left > 0 else TRAIN_SPEED_ALONE
	if was_shielded and not old_mother.shielded:
		banner.emit("OLD MOTHER IS ALONE: FULL STEAM!", Art.NEON_MAGENTA)


func _set_running(running: bool) -> void:
	super(running)
	for m in mortars:
		m.active = running
	for g in flame_gates:
		g.active = running
	for b in bikes:
		b.active = running
		b.car = car if running else null
	if old_mother != null:
		var train_on := running and train_started
		old_mother.active = train_on
		flak_car.active = train_on
		hook_car.active = train_on


func _enemy_destroyed(enemy: Enemy) -> void:
	if state != State.RUNNING:
		return
	if enemy is WallMortar:
		banner.emit("Wall mortar down! (%d left)" % mortars_left(), Art.BRASS)
	elif enemy == flak_car:
		banner.emit("Flak car wrecked!", Art.BRASS)
	elif enemy == hook_car:
		banner.emit("Hook car wrecked!", Art.BRASS)
	elif enemy == old_mother:
		banner.emit("OLD MOTHER IS DOWN! Through the Sunrise Gate!", Art.NEON_CYAN)


func _on_weak_spot() -> void:
	if state == State.RUNNING:
		banner.emit("WEAK SPOT! DOUBLE DAMAGE!", Color(1.0, 0.6, 0.2))


func _on_harpoon_released(broke_free: bool) -> void:
	if broke_free and state == State.RUNNING:
		banner.emit("Broke free!", Art.NEON_CYAN)


func mortars_left() -> int:
	var n := 0
	for m in mortars:
		if m.is_alive():
			n += 1
	return n


func _compute_rewards() -> void:
	stars = 1
	if mortars_left() == 0:
		stars = 2
		if elapsed < TARGET_TIME:
			stars = 3
	xmr_bonus = REPEAT_WIN_XMR if GameState.has_trophy("old_mother") else FIRST_WIN_XMR
	trophy = "old_mother"


## Total health of the train (0..1), for the boss bar.
func train_health() -> float:
	var total := 0.0
	var now := 0.0
	for e: Enemy in [flak_car, hook_car, old_mother]:
		total += e.max_health
		now += e.health
	return now / total


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var dead := Color(0.3, 0.3, 0.3)
	var markers: Array[Dictionary] = []
	markers.append({"t": outer_gate_s / track.length, "color": Art.RUST, "r": 6.0, "ring": true})
	markers.append({"t": back_gate_s / track.length, "color": Art.RUST, "r": 6.0, "ring": true})
	for m in mortars:
		markers.append({"t": m.progress / track.length, "color": Art.RUSTBORN_RED if m.is_alive() else dead, "r": 4.0, "ring": false})
	if part != Part.KILLING_FLOOR and not _smoke_done:
		markers.append({"t": clampf(smoke_progress / track.length, 0.0, 1.0), "color": SMOKE.lightened(0.2), "r": 9.0, "ring": false})
	markers.append({"t": old_mother.progress / track.length, "color": Art.RUSTBORN_RED.lightened(0.2) if old_mother.is_alive() else dead, "r": 9.0, "ring": true})
	return markers


func hud_info() -> String:
	var s := player_progress()
	match part:
		Part.KILLING_FLOOR:
			return "Outer gate in %d m   ·   it shuts in %d s   ·   mortars %d / %d" % [int(maxf(outer_gate_s - s, 0.0)), int(ceilf(gate_time_left())), mortars_left(), mortars.size()]
		Part.FURNACE_GATE:
			return "Back gate in %d m   ·   smoke %d m behind" % [int(maxf(back_gate_s - s, 0.0)), int(maxf(smoke_gap(), 0.0))]
	if old_mother.is_alive():
		return "Old Mother %d m ahead   ·   %d m to the Sunrise Gate" % [int(maxf(old_mother.progress - s, 0.0)), int(maxf(track.length - TRAIN_ARRIVE_MARGIN - old_mother.progress, 0.0))]
	return "Sunrise Gate in %d m" % int(maxf(track.length - s, 0.0))


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (3 stars: all mortars + under " + MissionHud.format_time(TARGET_TIME) + ")"


func hud_health_bar() -> Dictionary:
	match part:
		Part.KILLING_FLOOR:
			return {"label": "GATE", "value": gate_time_left() / GATE_CLOSE_TIME, "color": Art.RUST.lightened(0.2)}
		Part.FURNACE_GATE:
			return {"label": "SMOKE GAP", "value": clampf(smoke_gap() / 150.0, 0.0, 1.0), "color": Color(0.55, 0.5, 0.47)}
	return {"label": "OLD MOTHER", "value": train_health(), "color": Art.RUSTBORN_RED.lightened(0.15)}


func hud_alert() -> String:
	if state != State.RUNNING:
		return ""
	if hook_car.harpoon_attached:
		return "HARPOONED!  HOLD BOOST TO BREAK FREE"
	if in_smoke:
		return "IN THE SMOKE!  GET OUT!"
	if part == Part.KILLING_FLOOR and gate_time_left() < 10.0:
		return "THE GATE IS CLOSING!"
	return ""


func hud_warning() -> String:
	if old_mother.is_alive() and train_started:
		if old_mother.brake_warning() or old_mother.is_braking():
			return "BRAKE LIGHTS - GET OUT FROM BEHIND HER!"
		if old_mother.vent_warning():
			return "STEAM VENTS - KEEP AWAY FROM HER SIDES!"
		if old_mother.shielded and player_progress() > hook_car.progress - 5.0:
			return "SHIELDED - WRECK HER CARS FIRST!"
	if hook_car.is_alive() and hook_car.attack_state == ConvoyTruck.Attack.WINDUP:
		return "HARPOON AIMING - STEER AWAY!"
	if flak_car.is_alive() and flak_car.attack_state == ConvoyTruck.Attack.WINDUP:
		return "TURRET CHARGING - DODGE!"
	for c in get_tree().get_nodes_in_group("charges"):
		var charge := c as DroneCharge
		if charge != null and charge.is_armed() and charge.global_position.distance_to(car.model.global_position) < charge.radius + 6.0:
			return "INCOMING - GET OUT OF THE RING!"
	if part == Part.FURNACE_GATE:
		for g in flame_gates:
			var ahead := track.closest_offset(g.global_position) - player_progress()
			if ahead > 0.0 and ahead < 50.0 and (g.is_on() or g.time_to_on() < FlameGate.WARN_TIME):
				return "FLAME GATE - WAIT FOR IT!"
		if smoke_gap() < 40.0:
			return "THE SMOKE IS RIGHT BEHIND YOU!"
	return ""


func star_rules() -> String:
	return "1 star: through  ·  2: every wall mortar down  ·  3: also under " + MissionHud.format_time(TARGET_TIME)


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# The Killing Floor: a canyon up to Gearjaw's outer wall
		Vector3(0, 0, 0), Vector3(0, 0, -250), Vector3(50, 0, -450), Vector3(20, 0, -650),
		Vector3(-40, 0, -850), Vector3(-40, 0, -1050), Vector3(0, 0, -1250), Vector3(0, 0, -1420),
		# The Furnace Gate: through the fortress
		Vector3(0, 0, -1560), Vector3(70, 0, -1680), Vector3(190, 0, -1700), Vector3(270, 0, -1800),
		Vector3(280, 0, -1980), Vector3(220, 0, -2140), Vector3(230, 0, -2320), Vector3(280, 0, -2440),
		# The Iron Mile: an old rail embankment to the Sunrise Gate
		# (2026-12-06: about 20% longer, and twice as wide, so Old Mother can be caught)
		Vector3(300, 0, -2600), Vector3(300, 0, -3000), Vector3(340, 0, -3400), Vector3(340, 0, -3800),
		Vector3(300, 0, -4200), Vector3(300, 0, -4600), Vector3(320, 0, -5000), Vector3(320, 0, -5450),
	])
	var sections: Array[Dictionary] = [
		{"name": "killing_floor", "until": 7, "wall_height": 12.0,
			"wall_color": Art.RUST.lerp(Art.SAND, 0.2), "road_color": Art.SAND.darkened(0.2)},
		{"name": "fortress", "until": 15, "wall_height": 14.0,
			"wall_color": Art.RUST.darkened(0.25), "road_color": Color("3b302a"), "surface": "asphalt"},
		{"name": "iron_mile", "until": 23, "wall_height": 1.5, "width": IRON_MILE_WIDTH,
			"wall_color": Color("6e5f50"), "road_color": Color("5a4a3c")},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var rock := Art.mat(Art.RUST.lerp(Art.OIL, 0.3), 1.0)
	var rust := Art.mat(Art.RUST.darkened(0.15), 1.0)
	var wood := Art.mat(Color("4a3a2c"), 1.0)
	var s := 30.0
	while s < track.length - 60.0:
		var section := String(track.section_at(s)["name"])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(3.0, 12.0))
		match section:
			"killing_floor":
				var r := _rng.randf_range(2.0, 4.5)
				Art.lumpy_sphere(self, r, r * 1.5, pos + Vector3.UP * 8.0, rock)   # boulders on the cliff tops
			"fortress":
				var h := _rng.randf_range(16.0, 28.0)
				Art.box(self, Vector3(10, h, 10), pos + Vector3(side * 4.0, h * 0.5, 0), rust)   # furnace halls
				Art.box(self, Vector3(0.4, 2.0, 6.0), pos + Vector3(side * -1.0, h * 0.6, 0), Art.neon(Color(1.0, 0.45, 0.1), 2.5))   # glowing windows
			_:
				Art.box(self, Vector3(0.4, 7.0, 0.4), pos + Vector3(0, 3.5, 0), wood)   # telegraph poles
				Art.box(self, Vector3(2.4, 0.2, 0.2), pos + Vector3(0, 6.6, 0), wood)
		s += _rng.randf_range(26.0, 42.0)
	# Rail sleepers along the Iron Mile, under the train.
	var mile := track.sections[2]
	var sleeper := Art.mat(Color("3a2e25"), 1.0)
	var ss: float = float(mile["start"]) + 4.0
	while ss < float(mile["end"]) - 10.0:
		var xf := track.transform_at(ss, 0.0, 0.08)
		var b := Art.box(self, Vector3(5.0, 0.12, 0.6), Vector3.ZERO, sleeper)
		b.global_transform = xf
		ss += 6.0
	# Wreck fields: half the road blocked.
	for field in WRECK_FIELDS:
		for i in 3:
			var wreck := Obstacle.new()
			wreck.kind = "wreck"
			wreck.lifetime = 1.0e9
			add_child(wreck)
			var lane := float(field[1]) * (2.0 + i * 3.6)
			wreck.global_transform = track.transform_at(float(field[0]) + i * 5.0, lane, 0.0)
	_start_line()


## Machinery along both fortress walls, so the road there is only 16 m wide.
func _build_fortress_machinery() -> void:
	var body := StaticBody3D.new()
	body.name = "FortressMachinery"
	add_child(body)
	var iron := Art.mat(Art.OIL.lightened(0.12), 0.7, 0.4)
	var brass := Art.mat(Art.BRASS.darkened(0.2), 0.5, 0.7)
	var fortress := track.sections[1]
	var start: float = float(fortress["start"]) + 20.0
	var end: float = float(fortress["end"]) - 20.0
	var depth := Track.WIDTH * 0.5 - NARROW_HALF
	var s := start
	while s < end:
		var sn := minf(s + 10.0, end)
		for side: float in [-1.0, 1.0]:
			var lane := side * (NARROW_HALF + depth * 0.5)
			var a := track.point_at(s) + track.right_at(s) * lane
			var b := track.point_at(sn) + track.right_at(sn) * lane
			var basis := Basis.looking_at((b - a).normalized())
			var h := _rng.randf_range(2.5, 5.0)
			var size := Vector3(depth, h, a.distance_to(b) + 0.6)
			var mid := (a + b) * 0.5
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(depth, 6.0, size.z)
			shape.shape = box
			shape.transform = Transform3D(basis, mid + Vector3.UP * 3.0)
			body.add_child(shape)
			var mesh := Art.box(self, size, Vector3.ZERO, iron)
			mesh.global_transform = Transform3D(basis, mid + Vector3.UP * h * 0.5)
			if _rng.randf() < 0.35:
				var pipe := Art.cylinder(self, 0.5, size.z, Vector3.ZERO, brass, 8)
				pipe.global_transform = Transform3D(basis * Basis(Vector3.RIGHT, PI / 2.0), mid + Vector3.UP * (h + 0.5))
		s = sn
	# Gantries over the road (no collision; high enough to drive under).
	var gs := start + 60.0
	while gs < end:
		var g := Art.box(self, Vector3(Track.WIDTH + 4.0, 1.2, 2.0), Vector3.ZERO, iron)
		g.global_transform = track.transform_at(gs, 0.0, 11.0)
		gs += 140.0
	# Flame gates.
	for fg in FLAME_GATES:
		var gate := FlameGate.new()
		gate.phase = float(fg[1])
		add_child(gate)
		gate.global_transform = track.transform_at(outer_gate_s + float(fg[0]), 0.0, 0.0)
		flame_gates.append(gate)


## Gearjaw's outer wall: rust towers and a portcullis that lowers and shuts.
func _build_outer_gate() -> void:
	var gate := StaticBody3D.new()
	gate.name = "OuterGate"
	add_child(gate)
	gate.global_transform = track.transform_at(outer_gate_s, 0.0, 0.0)
	var rust := Art.mat(Art.RUST.darkened(0.1), 1.0)
	var red := Art.mat(Art.RUSTBORN_RED, 0.8)
	var brass := Art.mat(Art.BRASS, 0.4, 0.8)
	for x: float in [-1.0, 1.0]:
		Art.box(gate, Vector3(30.0, 22.0, 4.0), Vector3(x * (Track.WIDTH * 0.5 + 15.0), 11, 0), rust)   # wall
		Art.cylinder(gate, 4.0, 28.0, Vector3(x * (Track.WIDTH * 0.5 + 3.0), 14, 0), rust, 8)              # towers
		Art.cone(gate, 4.8, 6.0, Vector3(x * (Track.WIDTH * 0.5 + 3.0), 31, 0), brass)
	Art.box(gate, Vector3(Track.WIDTH + 8.0, 6.0, 4.0), Vector3(0, 20, 0), rust)                         # lintel
	_gate_doors = Node3D.new()
	_gate_doors.position.y = 12.0
	gate.add_child(_gate_doors)
	Art.box(_gate_doors, Vector3(Track.WIDTH + 2.0, 10.0, 0.8), Vector3.ZERO, red)
	var x := -Track.WIDTH * 0.5
	while x <= Track.WIDTH * 0.5:
		Art.cone(_gate_doors, 0.35, 1.6, Vector3(x, -5.6, 0), brass).rotation.x = PI   # spikes on the bottom edge
		x += 2.0
	_gate_body = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Track.WIDTH + 4.0, 12.0, 2.0)
	_gate_body.shape = box
	_gate_body.position = Vector3(0, 6, 0)
	_gate_body.disabled = true
	gate.add_child(_gate_body)


## The back gate out of the fortress: broken open.
func _build_back_gate() -> void:
	var gate := Node3D.new()
	add_child(gate)
	gate.global_transform = track.transform_at(back_gate_s, 0.0, 0.0)
	var rust := Art.mat(Art.RUST.darkened(0.2), 1.0)
	for x: float in [-1.0, 1.0]:
		Art.cylinder(gate, 3.5, 22.0, Vector3(x * (Track.WIDTH * 0.5 + 3.0), 11, 0), rust, 8)
		var door := Art.box(gate, Vector3(12.0, 10.0, 0.6), Vector3(x * (Track.WIDTH * 0.5 + 8.0), 5, 4.0), Art.mat(Art.RUSTBORN_RED.darkened(0.2)))
		door.rotation.y = x * 0.9
	Art.box(gate, Vector3(Track.WIDTH + 8.0, 4.0, 3.0), Vector3(0, 20, 0), rust)


## The Sunrise Gate at the end of the Iron Mile: an old brass arch with a sun disc.
func _build_sunrise_gate() -> void:
	var gate := StaticBody3D.new()
	gate.name = "SunriseGate"
	add_child(gate)
	gate.global_transform = track.transform_at(track.length, 0.0, 0.0)
	var gate_w := track.width_at(track.length)
	var stone := Art.mat(Color("8a7a62"), 1.0)
	var brass := Art.mat(Art.BRASS, 0.35, 0.85)
	for x: float in [-1.0, 1.0]:
		Art.box(gate, Vector3(6.0, 24.0, 6.0), Vector3(x * (gate_w * 0.5 + 4.0), 12, 0), stone)
		Art.box(gate, Vector3(40.0, 10.0, 3.0), Vector3(x * (gate_w * 0.5 + 26.0), 5, 0), stone)
	Art.box(gate, Vector3(gate_w + 14.0, 4.0, 6.0), Vector3(0, 26, 0), stone)
	var sun := Art.cylinder(gate, 6.0, 0.6, Vector3(0, 34, 0), Art.neon(Color(1.0, 0.7, 0.25), 2.0), 20)
	sun.rotation.x = PI / 2.0
	for i in 8:
		var ray := Art.box(gate, Vector3(0.6, 5.0, 0.3), Vector3.ZERO, brass)
		var ang := i * TAU / 8.0
		ray.position = Vector3(sin(ang) * 9.0, 34 + cos(ang) * 9.0, 0)
		ray.rotation.z = -ang
	# Beyond the gate: a wall so nobody drives off the end of the world.
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(gate_w + 40.0, 10.0, 2.0)
	shape.shape = box
	shape.position = Vector3(0, 5, -40)
	gate.add_child(shape)


func _build_smoke_wall() -> void:
	_smoke_wall = Node3D.new()
	_smoke_wall.name = "SmokeWall"
	_smoke_wall.visible = false
	add_child(_smoke_wall)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var layer := Art.box(_smoke_wall, Vector3(80, 50, 2), Vector3(0, 25, 8.0 + i * 6.0), mat)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke_layers.append(layer)
	var embers := CPUParticles3D.new()
	embers.amount = 50
	embers.lifetime = 1.6
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(10, 6, 2)
	embers.direction = Vector3(0, 0.4, -1)
	embers.spread = 30.0
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 16.0
	embers.gravity = Vector3.ZERO
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	var spark := SphereMesh.new()
	spark.radius = 0.25
	spark.height = 0.5
	spark.radial_segments = 4
	spark.rings = 2
	spark.material = Art.neon(Color(1.0, 0.45, 0.1), 4.0)
	embers.mesh = spark
	embers.position = Vector3(0, 6, 9)
	_smoke_wall.add_child(embers)


func _spawn_enemies() -> void:
	for o in get_tree().get_nodes_in_group("obstacles"):
		(o as Obstacle).car = car
	for g in flame_gates:
		g.car = car
	# Wall mortars on platforms over the canyon edge.
	for spec in MORTARS:
		var m := WallMortar.new()
		m.track = track
		m.car = car
		m.progress = float(spec[0])
		m.max_health = HEALTH["mortar"]
		m.scrap_value = SCRAP["mortar"]
		m.gun_damage_factor = 1.0
		# Placed before it enters the tree (the mission sits at the origin), so it never
		# appears for a frame at the start line, where the car is.
		m.transform = track.transform_at(m.progress, float(spec[1]) * (Track.WIDTH * 0.5 - 1.0), 15.0)
		_add_enemy(m)
		mortars.append(m)
	# Old Mother and her cars wait past the back gate.
	old_mother = OldMother.new()
	old_mother.track = track
	old_mother.car = car
	old_mother.progress = back_gate_s + TRAIN_HEAD_START
	old_mother.speed = TRAIN_SPEED
	old_mother.max_health = HEALTH["old_mother"]
	old_mother.scrap_value = SCRAP["old_mother"]
	old_mother.gun_damage_factor = TRAIN_GUN_DAMAGE_FACTOR
	old_mother.transform = track.transform_at(old_mother.progress, 0.0, OldMother.HEIGHT)   # see the mortars
	_add_enemy(old_mother)
	old_mother.weak_spot_opened.connect(_on_weak_spot)
	hook_car = _train_car("cargo", "hook", 15.0)
	flak_car = _train_car("escort", "flak", 29.0)
	flak_car.burst_shots = 5
	flak_car.bolt_damage = 3.5
	hook_car.harpoon_released.connect(_on_harpoon_released)


func _train_car(kind: String, id: String, behind: float) -> ConvoyTruck:
	var truck := ConvoyTruck.new()
	truck.kind = kind
	truck.sway = 0.0
	truck.track = track
	truck.car = car
	truck.progress = old_mother.progress - behind
	truck.base_lane = 0.0
	truck.speed = TRAIN_SPEED
	truck.max_health = HEALTH[id]
	truck.scrap_value = SCRAP[id]
	truck.gun_damage_factor = TRAIN_GUN_DAMAGE_FACTOR
	truck.transform = track.transform_at(truck.progress, 0.0, ConvoyTruck.HEIGHT)
	_add_enemy(truck)
	return truck
