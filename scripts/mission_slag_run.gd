class_name MissionSlagRun
extends Mission
## Zone 2, "The Slag Run" (docs/zone2.md): from Holdfast Dam through the old
## foundry's slag field to Rustcradle. A clan duel: the Rustcradle clans let
## nobody in who hasn't beaten their champion, the Smelter, to the camp. Tests
## the armour: the rig swings into you and blocks you, clan buggies shove you,
## and the field burns: slag pools, slag geysers, and molten slag poured from
## the old foundry's gantries.
## Win: reach Rustcradle before the Smelter (wrecking it on the way settles the
## duel too, but you still have to drive in). Lose: wrecked, or the Smelter
## gets there first. Fixed difficulty (zone 2 Heat starts with the new car).
## Stars by time: ★ win · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const RIG_SPEED := 32.0
## The Smelter starts ahead of you in the middle of the road: you have to get past.
const RIG_HEAD_START := 35.0
const RIG_START_LANE := 0.0
const ARRIVE_MARGIN := 25.0
const STAR_2_TIME := 66.0
const STAR_3_TIME := 61.0
## XMR: every win, plus the stars; wrecking the Smelter and the first win
## (Rustcradle's favour) pay extra.
const BONUS_XMR := 130
const STAR_XMR := {2: 40, 3: 80}
const WRECK_XMR := 150
const FAVOUR_XMR := 200
const HEALTH := {"rig": 1400.0, "buggy": 60.0}
const SCRAP := {"rig": 60, "buggy": 10}
const RIG_GUN_DAMAGE_FACTOR := 0.2
const BUGGY_GUN_DAMAGE_FACTOR := 0.6
## Clan buggy waves (player progress in metres) and how many buggies.
const BUGGY_WAVES := [[220.0, 2], [950.0, 3], [1800.0, 2]]
## Molten slag poured from the gantries: fuse, radius, damage.
const POUR_FUSE := 1.6
const POUR_RADIUS := 4.5
const POUR_DAMAGE := 15.0
const SLAG_GLOW := Color(1.0, 0.42, 0.1)
const CLAN := Color("d8862a")

var rig: WarRig
var buggies: Array[RaiderBike] = []
var pools: Array[SlagPool] = []
var geysers: Array[SlagGeyser] = []
var in_slag: bool = false
var _drift: CPUParticles3D
var rig_wrecked: bool = false
## The first win is Rustcradle's favour (decided when the road starts).
var favour_run: bool = false

var _gantries: Array[float] = []      # track progress of each pouring gantry
var _gantry_fired: Array[bool] = []
var _next_wave: int = 0


func _init() -> void:
	zone2 = true   # zone 2 Heat (starts with the Boilerback)


func _build_level() -> void:
	favour_run = not GameState.favours.has("rustcradle")
	_build_track()
	World.add_ground(self, Vector3(-10, 0, -1250), 3200.0)
	_smoky_sky()
	_decorate()
	_build_slag_field()
	_build_geysers()
	_build_gantries()
	_build_camp_gate()
	music = "convoy"


func _go_text() -> String:
	return "GO! Beat the Smelter to Rustcradle!"


func _set_running(running: bool) -> void:
	super(running)
	if rig != null:
		rig.active = running
	for b in buggies:
		b.active = running
	for g in geysers:
		g.active = running


func _update_running(_delta: float) -> void:
	var s := player_progress()
	_update_slag(s)
	_update_gantries(s)
	_buggy_waves(s)
	if rig.is_alive():
		rig.home_lane = sin(rig.progress / 90.0) * 5.0
	if s >= track.length - ARRIVE_MARGIN:
		if rig_wrecked:
			_finish(true, "You wrecked the Smelter and drove into Rustcradle. The clans make room.")
		else:
			_finish(true, "You beat the Smelter to Rustcradle. The clans bang their spanners for you.")
	elif rig.is_alive() and rig.progress >= track.length - ARRIVE_MARGIN:
		_finish(false, "The Smelter reached Rustcradle first. The clans cheer for their champion.")


## Slag pools burn while you're in them and drag a little.
func _update_slag(s: float) -> void:
	in_slag = false
	var pos := car.model.global_position
	for p in pools:
		if not is_instance_valid(p) or not p.is_hot():
			continue
		if absf(track.closest_offset(p.global_position) - s) > 14.0:
			continue
		if p.contains(pos):
			in_slag = true
			break
	if not in_slag:
		return
	car.take_damage(SlagPool.DAMAGE_PER_SEC * get_physics_process_delta_time(), "slag")
	var v := car.ball.linear_velocity
	v.y = 0.0
	if v.length() > 4.0:
		car.external_accel -= v.normalized() * SlagPool.DRAG


## Each gantry tips its ladles once, timed for where you'll be when the slag lands:
## one on your line, one beside it. Steer out of the orange rings.
func _update_gantries(s: float) -> void:
	var speed := maxf(car.get_speed(), 15.0)
	for i in _gantries.size():
		if _gantry_fired[i]:
			continue
		var gs := _gantries[i]
		if gs - s > speed * POUR_FUSE + 4.0 or gs < s:
			continue
		_gantry_fired[i] = true
		var car_lane := track.lane_of(car.model.global_position, s)
		var half := track.width_at(gs) * 0.5 - 2.0
		var lanes := [clampf(car_lane + randf_range(-1.5, 1.5), -half, half)]
		var other := car_lane + (7.5 if car_lane < 0.0 else -7.5) * randf_range(0.9, 1.2)
		lanes.append(clampf(other, -half, half))
		for lane: float in lanes:
			var at := track.point_at(gs) + track.right_at(gs) * lane
			_pour(at, track.point_at(gs) + track.right_at(gs) * lane + Vector3.UP * 11.0)


func _pour(at: Vector3, from: Vector3) -> void:
	var charge := DroneCharge.new()
	charge.car = car
	charge.fuse = POUR_FUSE
	charge.radius = POUR_RADIUS
	charge.damage = POUR_DAMAGE
	charge.source = "pour"
	charge.ring_color = SLAG_GLOW
	add_child(charge)
	charge.arm(at, from)


func _buggy_waves(s: float) -> void:
	if _next_wave >= BUGGY_WAVES.size() or s < float(BUGGY_WAVES[_next_wave][0]):
		return
	var count := int(BUGGY_WAVES[_next_wave][1])
	_next_wave += 1
	for i in count:
		var lane := -7.0 + 14.0 * float(i) / maxf(count - 1, 1)
		var buggy := ClanBuggy.new()
		buggy.track = track
		buggy.car = car
		buggy.progress = s + 60.0 + 6.0 * i
		buggy.lane = lane
		buggy.convoy_speed = 28.0
		buggy.max_health = HEALTH["buggy"]
		buggy.scrap_value = SCRAP["buggy"]
		buggy.gun_damage_factor = BUGGY_GUN_DAMAGE_FACTOR
		_add_enemy(buggy)
		buggy.active = true
		buggy.release()
		buggies.append(buggy)
	banner.emit("Clan buggies! They want you in the slag!", CLAN.lightened(0.2))


func _on_rig_slag(at_progress: float, lane: float) -> void:
	if at_progress < 0.0:
		return
	var pool := SlagPool.new()
	pool.half_length = 3.5
	pool.half_width = 2.6
	pool.lifetime = 9.0
	add_child(pool)
	pool.global_transform = track.transform_at(at_progress, lane, 0.0)
	pools.append(pool)


func _enemy_destroyed(enemy: Enemy) -> void:
	if enemy == rig:
		rig_wrecked = true
		banner.emit("The Smelter is wrecked! Drive it home!", CLAN.lightened(0.3))


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + (WRECK_XMR if rig_wrecked else 0) + (FAVOUR_XMR if favour_run else 0)


## Metres the Smelter is ahead of you (negative: behind).
func rig_lead() -> float:
	return rig.progress - player_progress()


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(rig.progress / track.length, 0.0, 1.0), "color": CLAN if rig.is_alive() else Color(0.35, 0.3, 0.28), "r": 9.0, "ring": true})
	for b in buggies:
		if b.is_alive():
			markers.append({"t": clampf(b.progress / track.length, 0.0, 1.0), "color": CLAN.darkened(0.2), "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	var left := "Rustcradle in %d m" % int(maxf(track.length - player_progress(), 0.0))
	if not rig.is_alive():
		return left + "   ·   the Smelter is wrecked"
	var lead := rig_lead()
	if lead > 0.0:
		return left + "   ·   the Smelter %d m ahead" % int(lead)
	return left + "   ·   the Smelter %d m behind" % int(-lead)


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	if rig == null:
		return {}
	return {"label": "THE SMELTER", "value": rig.health / rig.max_health, "color": CLAN}


func hud_alert() -> String:
	if state == State.RUNNING and rig.is_alive() and rig.swing_warning():
		return "THE SMELTER SWINGS IN!"
	return ""


func hud_warning() -> String:
	if in_slag:
		return "SLAG! IT BURNS"
	for g in geysers:
		if g.is_warning() and g.global_position.distance_to(car.model.global_position) < 30.0:
			return "GEYSER ABOUT TO BLOW!"
	if rig.is_alive() and rig_lead() > 0.0 and rig_lead() < 30.0:
		return "RIGHT BEHIND IT: WATCH FOR SLAG"
	return ""


func star_rules() -> String:
	return "1 star: beat the Smelter to Rustcradle  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(_track_points(), _track_sections(), [])


## Holdfast Dam to Rustcradle.
func _track_points() -> PackedVector3Array:
	return PackedVector3Array([
		# Out of Holdfast's valley: the clans' start line
		Vector3(0, 0, 0), Vector3(0, 0, -180),
		# The slag field: causeways between the pools
		Vector3(-30, 0, -350), Vector3(-60, 0, -520), Vector3(-20, 0, -700), Vector3(30, 0, -880), Vector3(30, 0, -1040),
		# The vents: slag geysers
		Vector3(-10, 0, -1210), Vector3(-40, 0, -1380), Vector3(-20, 0, -1560), Vector3(20, 0, -1720),
		# The old foundry: pouring gantries over the road
		Vector3(40, 0, -1900), Vector3(20, 0, -2080), Vector3(0, 0, -2240),
		# The run in to Rustcradle
		Vector3(0, 0, -2420), Vector3(0, 0, -2560),
	])


func _track_sections() -> Array[Dictionary]:
	return [
		{"name": "start", "until": 1, "wall_height": 3.0,
			"wall_color": Color("5a4a40"), "road_color": Color("6e5e50")},
		{"name": "slag_field", "until": 6, "wall_height": 0.9,
			"wall_color": Color("2e2420"), "road_color": Color("4a3e38"), "surface": "slag"},
		{"name": "vents", "until": 10, "wall_height": 1.2,
			"wall_color": Color("342824"), "road_color": Color("51433b"), "surface": "slag"},
		{"name": "foundry", "until": 13, "wall_height": 4.0,
			"wall_color": Color("5c4b40"), "road_color": Color("5a5048"), "stripes": true},
		{"name": "camp_run", "until": 15, "wall_height": 3.5,
			"wall_color": Color("7a5a3e"), "road_color": Color("6a5a48")},
	]


## The section with this name (the return road has them in the other order).
func _section(section_name: String) -> Dictionary:
	for sec in track.sections:
		if sec["name"] == section_name:
			return sec
	return {}


## The foundry country: black slag ground, a smoky sky, an orange haze.
func _smoky_sky() -> void:
	horizon.style = "stacks"
	World.set_ground(self, Color("17100d"), "slag")
	World.set_sky_colors(environment.sky.sky_material, Color("5a4a44"), Color("a87a5a"), Color("2e2420"))
	environment.fog_light_color = Color("4e3026")
	environment.fog_density = 0.0055
	environment.ambient_light_energy = 0.55
	World.grade(environment, true)
	# Black slag doesn't mirror the sky: without this the ground and walls
	# catch the bright haze at grazing angles and read as pale sand.
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# The sun is a dull disc through the smoke; the slag does the lighting.
	for c in get_children():
		if c is DirectionalLight3D:
			(c as DirectionalLight3D).light_energy = 0.9
			(c as DirectionalLight3D).light_color = Color(1.0, 0.8, 0.65)
	_ember_drift()


func _decorate() -> void:
	var slag_rock := Art.mat(Color("2a211d"), 1.0)
	var iron := Art.mat(Color("4a3e36"), 0.8, 0.4)
	var banner_mat := Art.mat(CLAN, 0.9)
	var s := 20.0
	while s < track.length - 60.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 18.0))
		match section["name"]:
			"start":
				# Clan banners along the start straight.
				Art.cylinder(self, 0.15, 7.0, pos + Vector3(0, 3.5, 0), iron)
				Art.box(self, Vector3(0.1, 2.5, 1.6), pos + Vector3(0, 5.6, 0.8), banner_mat)
			"slag_field", "vents":
				# Molten slag lakes beyond the low walls, dark slag heaps, and
				# cold slag flows with a few cracks still glowing.
				if _rng.randf() < 0.5:
					_decor_pool(pos, _rng.randf_range(5.0, 11.0), _rng.randf_range(7.0, 15.0), 1.0)
				else:
					var r := _rng.randf_range(2.0, 5.0)
					Art.lumpy_sphere(self, r, r * 0.9, pos + Vector3(0, r * 0.3, 0), slag_rock)
				if _rng.randf() < 0.6:
					var far := track.beside(s + _rng.randf_range(-8.0, 8.0), -side, _rng.randf_range(5.0, 24.0))
					_decor_pool(far, _rng.randf_range(4.0, 9.0), _rng.randf_range(6.0, 14.0), _rng.randf_range(0.1, 0.25))
			"foundry":
				# Chimneys and the foundry's broken sheds.
				if _rng.randf() < 0.4:
					var h := _rng.randf_range(18.0, 30.0)
					Art.cylinder(self, 1.6, h, pos + Vector3(0, h * 0.5, 0), Art.mat(Color("6a4a3a"), 0.95), 10)
				else:
					var h := _rng.randf_range(6.0, 10.0)
					var shed := Art.box(self, Vector3(12, h, 9), pos + Vector3(0, h * 0.5, 0), iron)
					shed.rotation.y = _rng.randf_range(-0.3, 0.3)
			_:
				# Stacks of wrecked cars: the clans' scrap.
				for k in _rng.randi_range(2, 4):
					var w := Art.box(self, Vector3(2.2, 1.3, 4.2), pos + Vector3(_rng.randf_range(-0.4, 0.4), 0.65 + k * 1.3, 0),
						Art.mat([Art.RUST, CLAN.darkened(0.3), Color("5a5a52"), Art.RUSTBORN_RED][_rng.randi() % 4], 0.9, 0.2))
					w.rotation.y = _rng.randf_range(-0.5, 0.5)
		s += _rng.randf_range(20.0, 34.0)
	_start_line()


## A slag lake or cold flow off the road (no damage).
func _decor_pool(pos: Vector3, half_width: float, half_length: float, heat: float) -> void:
	var pool := SlagPool.new()
	pool.decor = true
	pool.heat = heat
	pool.half_width = half_width
	pool.half_length = half_length
	add_child(pool)
	pool.global_position = Vector3(pos.x, 0.0, pos.z)
	pool.rotation.y = _rng.randf() * TAU


## Sparks and ash drifting over the whole run, round the camera.
func _ember_drift() -> void:
	var drift := CPUParticles3D.new()
	drift.name = "EmberDrift"
	drift.amount = 60
	drift.lifetime = 5.0
	drift.preprocess = 5.0
	drift.local_coords = false
	drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(35, 4, 35)
	drift.direction = Vector3(0.4, 1, 0.2)
	drift.spread = 40.0
	drift.initial_velocity_min = 0.6
	drift.initial_velocity_max = 2.0
	drift.gravity = Vector3(0.6, 0.3, 0.2)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.07, 0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	spark.material = m
	drift.mesh = spark
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.4, 0.6, 0.2, 0.0), Color(1.4, 0.6, 0.2, 1.0), Color(0.6, 0.2, 0.08, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	drift.color_ramp = g
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift)
	_drift = drift


func _process(_delta: float) -> void:
	if _drift != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_drift.global_position = cam.global_position + Vector3(0, 2, 0) - cam.global_basis.z * 20.0


## Slag pools on the causeway: staggered left and right, now and then on both
## sides with a gap in the middle. There's always a way through if you look ahead.
func _build_slag_field() -> void:
	var field := _section("slag_field")
	var s := float(field["start"]) + 50.0
	var side := 1.0
	while s < float(field["end"]) - 30.0:
		if _rng.randf() < 0.3:
			for sd: float in [-1.0, 1.0]:
				_add_pool(s, sd * 7.5, 3.6, _rng.randf_range(5.0, 7.0))
		else:
			_add_pool(s, side * _rng.randf_range(2.5, 6.0), _rng.randf_range(3.8, 5.2), _rng.randf_range(5.0, 8.0))
			side = -side
		s += _rng.randf_range(45.0, 70.0)


func _add_pool(s: float, lane: float, half_width: float, half_length: float) -> void:
	var pool := SlagPool.new()
	pool.half_width = half_width
	pool.half_length = half_length
	add_child(pool)
	pool.global_transform = track.transform_at(s, lane, 0.0)
	pools.append(pool)


## Rows of two vents; neighbours take turns, so you read which one is glowing.
func _build_geysers() -> void:
	var vents := _section("vents")
	var s := float(vents["start"]) + 40.0
	while s < float(vents["end"]) - 20.0:
		var a := _rng.randf_range(-8.0, -1.0)
		var b := a + _rng.randf_range(8.0, 12.0)
		var base := _rng.randf_range(0.0, 4.5)
		for k in 2:
			var g := SlagGeyser.new()
			g.period = 4.5
			g.phase = fmod(base + k * 2.25, 4.5)
			add_child(g)
			g.global_transform = track.transform_at(s, [a, b][k], 0.0)
			geysers.append(g)
		s += _rng.randf_range(55.0, 80.0)


## Gantries across the foundry road, each with two ladles of slag.
func _build_gantries() -> void:
	var foundry := _section("foundry")
	var iron := Art.mat(Color("3e342e"), 0.7, 0.5)
	var hot := Art.neon(SLAG_GLOW, 2.0)
	var s := float(foundry["start"]) + 60.0
	while s < float(foundry["end"]) - 30.0:
		var g := Node3D.new()
		add_child(g)
		g.global_transform = track.transform_at(s, 0.0, 0.0)
		var half := track.width_at(s) * 0.5 + 1.5
		for x: float in [-half, half]:
			Art.box(g, Vector3(1.2, 12.0, 1.2), Vector3(x, 6.0, 0), iron)
		Art.box(g, Vector3(half * 2.0 + 1.2, 1.2, 1.6), Vector3(0, 12.4, 0), iron)
		for x: float in [-5.0, 5.0]:
			Art.cylinder(g, 1.1, 1.6, Vector3(x, 10.6, 0), iron, 10)
			Art.cylinder(g, 0.9, 0.1, Vector3(x, 11.45, 0), hot, 10)
		_gantries.append(s)
		_gantry_fired.append(false)
		s += _rng.randf_range(80.0, 110.0)


## Rustcradle's gate: two towers of stacked wrecks, a scrap wall, a crane with
## a car hanging from it, and the clans' orange banners.
func _build_camp_gate() -> void:
	build_rustcradle_gate(self, track, _rng)


## Rustcradle's gate at the end of `track` (shared with Chrome Scar): a wall of
## stacked wrecks, the gate doors, clan banners and a crane with a car on its hook.
## at_start: the gate behind the start line instead (driving out of Rustcradle).
static func build_rustcradle_gate(parent: Node3D, track: Track, rng: RandomNumberGenerator, at_start: bool = false) -> void:
	var gate := StaticBody3D.new()
	gate.name = "RustcradleGate"
	parent.add_child(gate)
	if at_start:
		var xf := track.transform_at(0.0, 0.0, 0.0)
		gate.global_transform = Transform3D(xf.basis.rotated(Vector3.UP, PI), xf.origin)
	else:
		gate.global_transform = track.transform_at(track.length, 0.0, 0.0)
	var rust := Art.mat(Art.RUST, 0.9, 0.2)
	var dark := Art.mat(Art.OIL)
	var wall_size := Vector3(Track.WIDTH + 140.0, 12.0, 4.0)
	Art.box(gate, wall_size, Vector3(0, 6, -4), rust)
	Art.box(gate, Vector3(Track.WIDTH, 8.0, 0.6), Vector3(0, 4, -1.8), dark)         # the gate doors
	Art.box(gate, Vector3(Track.WIDTH + 2.0, 0.8, 0.8), Vector3(0, 8.6, -1.6), Art.neon(SLAG_GLOW, 2.0))
	for x: float in [-17.0, 17.0]:
		for k in 6:
			var w := Art.box(gate, Vector3(5.0, 2.2, 7.0), Vector3(x + rng.randf_range(-0.5, 0.5), 1.1 + k * 2.2, -2),
				Art.mat([Art.RUST, CLAN.darkened(0.3), Color("5a5a52")][k % 3], 0.9, 0.2))
			w.rotation.y = rng.randf_range(-0.3, 0.3)
		Art.box(gate, Vector3(0.1, 4.0, 2.4), Vector3(x, 15.5, 1.5), Art.mat(CLAN, 0.9))
	# The crane, with a car on its hook.
	Art.box(gate, Vector3(2.0, 30.0, 2.0), Vector3(30, 15, -8), dark)
	Art.box(gate, Vector3(26.0, 1.6, 1.6), Vector3(20, 29, -8), dark)
	Art.cylinder(gate, 0.08, 8.0, Vector3(9, 25, -8), dark, 4)
	Art.box(gate, Vector3(2.2, 1.4, 4.4), Vector3(9, 20.5, -8), Art.mat(Art.RUSTBORN_RED, 0.9, 0.2))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 6, -4)
	gate.add_child(shape)


func _spawn_enemies() -> void:
	for g in geysers:
		g.car = car
	rig = WarRig.new()
	rig.name = "TheSmelter"
	rig.track = track
	rig.car = car
	rig.progress = PLAYER_START + RIG_HEAD_START
	rig.lane = RIG_START_LANE
	rig.home_lane = RIG_START_LANE
	rig.speed = RIG_SPEED + TradeData.PACE_RIG * pace()
	rig.hunt_bonus = TradeData.PACE_RIG * pace()
	rig.max_health = HEALTH["rig"]
	rig.scrap_value = SCRAP["rig"]
	rig.gun_damage_factor = RIG_GUN_DAMAGE_FACTOR
	rig.transform = track.transform_at(rig.progress, rig.lane, WarRig.HEIGHT)
	_add_enemy(rig)
	rig.slag_dropped.connect(_on_rig_slag)
