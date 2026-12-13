class_name MissionSpillway
extends Mission
## Zone 2, "The Spillway" (docs/zone2.md): from the Sunrise Gate down the dry
## riverbed to Holdfast Dam. At GO you blow the old weir that starves Holdfast's
## reservoir, and the flood wave comes down the riverbed behind you. Tests the
## engine: the water is faster than a maxed zone 1 car without nitro, and the
## mudflats drag you back unless you dodge the mud or burn through it.
## Mudlark bikes (scavengers) harass you on the way. Fixed difficulty (no Heat
## yet: zone 2 Heat starts with the new car, docs/zone2.md).
## Win: reach the dam. Lose: wrecked (the water does 14 armour a second).
## Stars by time: ★ through · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const FLOOD_START := -50.0           ## Track metres; the player starts at 8.
const FLOOD_SPEED_START := 37.0
const FLOOD_SPEED_END := 46.5
const FLOOD_RAMP_TIME := 25.0
## The water catches up when the player gets far ahead, so it stays a threat.
const FLOOD_CATCHUP_GAP := 100.0
const FLOOD_CATCHUP_PER_M := 0.08
const FLOOD_CATCHUP_MAX := 10.0
const FLOOD_DAMAGE_PER_SEC := 14.0
## Once the water has caught you it loses its push (changed 2026-12-06, playtest:
## without nitro nobody got out again). Inside, the front moves at this share of
## your own speed, so driving on always gets you out, nitro or not...
const FLOOD_SLOW_INSIDE := 0.75
const FLOOD_CRAWL := 8.0             ## ...but it never quite stops.
## After it lets go, the wave has spent itself: it starts again at this speed and
## builds back to full over FLOOD_RECOVER_TIME (no catching up meanwhile).
const FLOOD_SPENT_SPEED := 30.0
const FLOOD_RECOVER_TIME := 8.0
const ARRIVE_MARGIN := 25.0
const STAR_2_TIME := 63.0
const STAR_3_TIME := 57.0
## XMR: every win, plus the stars; the first win (Holdfast's favour) pays extra.
const BONUS_XMR := 120
const STAR_XMR := {2: 40, 3: 80}
const FAVOUR_XMR := 200
const HEALTH := {"bike": 45.0}
const SCRAP := {"bike": 8}
const BIKE_GUN_DAMAGE_FACTOR := 0.5
## Mudlark bike waves (player progress in metres) and how many bikes.
const BIKE_WAVES := [[300.0, 3], [850.0, 4], [1450.0, 3], [2000.0, 4]]
const WATER := Color(0.36, 0.42, 0.42)
const FOAM := Color(0.86, 0.88, 0.84)

var flood_progress: float = FLOOD_START
var flood_speed: float = FLOOD_SPEED_START
var in_flood: bool = false
var in_mud: bool = false
var bikes: Array[RaiderBike] = []
var mud: Array[MudPatch] = []
## The first win is Holdfast's favour (decided when the road starts).
var favour_run: bool = false

var _flood_wall: Node3D
var _flood_layers: Array[MeshInstance3D] = []
var _spray: CPUParticles3D
var _base_fog_density: float = 0.006
var _base_fog_color: Color
var _next_wave: int = 0
var _roar: AudioStreamPlayer
var _recover: float = 0.0          # > 0: the wave is building back up after catching you


func _init() -> void:
	zone2 = true   # zone 2 Heat (starts with the Boilerback)


func _build_level() -> void:
	favour_run = not GameState.favours.has("holdfast_dam")
	_build_track()
	World.add_ground(self, Vector3(30, 0, -1200), 3200.0, "silt", Color("b49a6c"))
	_decorate()
	_build_weir()
	_build_dam()
	_build_flood_wall()
	_base_fog_density = environment.fog_density
	_base_fog_color = environment.fog_light_color
	music = "storm"
	_roar = Sfx.loop_2d("wind_loop", self, -30.0)


func _go_text() -> String:
	return "GO! The weir is down: outrun the flood!"


func _set_running(running: bool) -> void:
	super(running)
	if running and elapsed < 0.1:
		Sfx.play("explosion_big", _flood_wall.global_position)
	for b in bikes:
		b.active = running


func _update_running(delta: float) -> void:
	var s := player_progress()
	_update_flood(delta, s)
	_update_mud(s)
	_bike_waves(s)
	if s >= track.length - ARRIVE_MARGIN:
		_finish(true, "You beat the flood to Holdfast Dam. The reservoir is filling.")


## The flood wave speeds up over time and catches up when you're far ahead. Once
## it has caught you it slows to below your speed, and after you're out it needs
## a few seconds to build up again: fast for a driver who keeps the nitro going,
## forgiving for one who got caught.
func _update_flood(delta: float, s: float) -> void:
	var full := lerpf(FLOOD_SPEED_START, FLOOD_SPEED_END, clampf(elapsed / FLOOD_RAMP_TIME, 0.0, 1.0)) + TradeData.PACE_FLOOD * pace()
	if in_flood:
		flood_speed = minf(full, maxf(car.get_speed() * FLOOD_SLOW_INSIDE, FLOOD_CRAWL))
	elif _recover > 0.0:
		_recover = maxf(_recover - delta, 0.0)
		flood_speed = lerpf(FLOOD_SPENT_SPEED, full, 1.0 - _recover / FLOOD_RECOVER_TIME)
	else:
		flood_speed = full + clampf((flood_gap() - FLOOD_CATCHUP_GAP) * FLOOD_CATCHUP_PER_M, 0.0, FLOOD_CATCHUP_MAX)
	flood_progress += flood_speed * delta
	_flood_wall.global_transform = _flood_transform()
	var was_in := in_flood
	in_flood = s < flood_progress
	if was_in and not in_flood:
		_recover = FLOOD_RECOVER_TIME
		banner.emit("Out of the water!", Art.NEON_CYAN)
	_sweep_bikes()
	var closeness := clampf(1.0 - flood_gap() / 120.0, 0.0, 1.0)
	environment.fog_density = 0.05 if in_flood else lerpf(_base_fog_density, 0.015, closeness * closeness)
	environment.fog_light_color = _base_fog_color.lerp(WATER, closeness)
	_roar.volume_db = Sfx.base_db("wind_loop") + linear_to_db(1.0 if in_flood else 0.08 + 0.7 * closeness)
	_roar.pitch_scale = 0.7
	for layer in _flood_layers:
		layer.visible = not in_flood
	_spray.visible = not in_flood   # inside, the foam would fill the whole screen
	if in_flood:
		car.take_damage(FLOOD_DAMAGE_PER_SEC * delta, "flood")
		car.external_accel += track.right_at(s) * randf_range(-4.0, 4.0)


## Bikes the water catches are swept away (they can't chase you through it).
func _sweep_bikes() -> void:
	for b in bikes:
		if b.is_alive() and b.progress < flood_progress - 4.0:
			b.take_hit(1000.0, b.global_position)


## Mud drags the car back (half as much while the nitro burns).
func _update_mud(s: float) -> void:
	in_mud = false
	var pos := car.model.global_position
	for m in mud:
		if absf(track.closest_offset(m.global_position) - s) > 12.0:
			continue
		if m.contains(pos):
			in_mud = true
			break
	if not in_mud:
		return
	var v := car.ball.linear_velocity
	v.y = 0.0
	if v.length() > 4.0:
		var drag := MudPatch.DRAG * (MudPatch.BOOST_FACTOR if car.is_boosting else 1.0)
		car.external_accel -= v.normalized() * drag


func _bike_waves(s: float) -> void:
	if _next_wave >= BIKE_WAVES.size() or s < float(BIKE_WAVES[_next_wave][0]):
		return
	var count := int(BIKE_WAVES[_next_wave][1]) + TradeData.PACE_BIKES * pace()
	_next_wave += 1
	for i in count:
		var lane := -7.0 + 14.0 * float(i) / maxf(count - 1, 1)
		var bike := _make_bike(s + 60.0 + 6.0 * i, lane, 28.0, HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR)
		bike.active = true
		bike.release()
		bikes.append(bike)
	banner.emit("Mudlarks! Scavenger bikes out of the ruins!", Art.RUSTBORN_RED.lightened(0.3))


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + (FAVOUR_XMR if favour_run else 0)


func flood_gap() -> float:
	return player_progress() - flood_progress


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(flood_progress / track.length, 0.0, 1.0), "color": WATER.lightened(0.3), "r": 10.0, "ring": false})
	for b in bikes:
		if b.is_alive():
			markers.append({"t": clampf(b.progress / track.length, 0.0, 1.0), "color": Art.RUSTBORN_RED, "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	return "Holdfast Dam in %d m   ·   flood %d m behind" % [int(maxf(track.length - player_progress(), 0.0)), int(maxf(flood_gap(), 0.0))]


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	return {"label": "FLOOD GAP", "value": clampf(flood_gap() / 150.0, 0.0, 1.0), "color": WATER.lightened(0.25)}


func hud_alert() -> String:
	return "IN THE FLOOD!  GET OUT!" if in_flood and state == State.RUNNING else ""


func hud_warning() -> String:
	if in_mud:
		return "MUD! NITRO PUSHES THROUGH"
	if flood_gap() < 40.0:
		return "THE FLOOD IS RIGHT BEHIND YOU!"
	return ""


func star_rules() -> String:
	return "1 star: reach the dam  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# The gorge below the old weir
		Vector3(0, 0, 0), Vector3(0, 0, -180), Vector3(30, 0, -360),
		# The drowned town: an old river town, dry for twenty years
		Vector3(80, 0, -560), Vector3(80, 0, -760), Vector3(30, 0, -960), Vector3(30, 0, -1160),
		# The mudflats
		Vector3(-30, 0, -1360), Vector3(-30, 0, -1560), Vector3(20, 0, -1760), Vector3(60, 0, -1940),
		# Up to the dam
		Vector3(60, 0, -2140), Vector3(60, 0, -2420),
	])
	var sections: Array[Dictionary] = [
		{"name": "gorge", "until": 2, "wall_height": 14.0,
			"wall_color": Color("6e5a48"), "road_color": Color("8a7356")},
		{"name": "drowned_town", "until": 6, "wall_height": 2.5,
			"wall_color": Color("7a6a55"), "road_color": Color("80694f"), "surface": "mud"},
		{"name": "mudflats", "until": 10, "wall_height": 1.2,
			"wall_color": Color("6a5a46"), "road_color": Color("76604a"), "surface": "mud"},
		{"name": "dam_approach", "until": 12, "wall_height": 5.0,
			"wall_color": Color("8d8a80"), "road_color": Color("5f5b55"), "stripes": true},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var rock := Art.mat(Color("7a6450"), 1.0)
	var brick := Art.mat(Color("8a5a40"), 0.95)
	var roof := Art.mat(Art.RUST.darkened(0.1), 0.8, 0.3)
	var reeds := Art.mat(Color("6b6a3a"), 1.0)
	var s := 25.0
	while s < track.length - 60.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 16.0))
		match section["name"]:
			"gorge":
				var r := _rng.randf_range(2.0, 5.0)
				Art.lumpy_sphere(self, r, r * 1.4, pos + Vector3(0, r * 0.5, 0), rock)
			"drowned_town":
				# Silted-up houses with a waterline stain.
				var h := _rng.randf_range(5.0, 10.0)
				var house := Art.box(self, Vector3(8, h, 7), pos + Vector3(0, h * 0.5, 0), brick)
				house.rotation.y = _rng.randf() * TAU
				Art.box(self, Vector3(8.4, 0.5, 7.4), pos + Vector3(0, h * 0.55, 0), Art.mat(Color("4e4436")))
				if _rng.randf() < 0.5:
					var top := Art.box(self, Vector3(9, 0.6, 8), pos + Vector3(0, h + 0.3, 0), roof)
					top.rotation = Vector3(0, house.rotation.y, 0.12)
			"mudflats":
				Art.cone(self, 0.8, _rng.randf_range(1.5, 3.0), pos, reeds)
			_:
				# Concrete spillway blocks and brass gauge posts.
				Art.box(self, Vector3(4, 3, 4), pos + Vector3(0, 1.5, 0), Art.mat(Color("8d8a80")))
				if _rng.randf() < 0.4:
					Art.cylinder(self, 0.3, 6.0, pos + Vector3(0, 3, 0), Art.mat(Art.BRASS, 0.4, 0.7))
		s += _rng.randf_range(22.0, 38.0)
	# Wrecks of cars swept down in the last flood, in the drowned town.
	var town_section := track.sections[1]
	for i in 8:
		var ws := _rng.randf_range(float(town_section["start"]) + 40.0, float(town_section["end"]) - 20.0)
		var wreck := Obstacle.new()
		wreck.kind = "wreck"
		wreck.lifetime = 1.0e9
		add_child(wreck)
		wreck.global_transform = track.transform_at(ws, _rng.randf_range(-8.0, 8.0), 0.0)
	# Mud on the flats: staggered so there's always a way round, if you look ahead.
	var flats := track.sections[2]
	var ms := float(flats["start"]) + 40.0
	var lane_side := 1.0
	while ms < float(flats["end"]) - 30.0:
		var patch := MudPatch.new()
		patch.half_length = _rng.randf_range(6.0, 9.0)
		patch.half_width = _rng.randf_range(4.0, 6.0)
		add_child(patch)
		patch.global_transform = track.transform_at(ms, lane_side * _rng.randf_range(2.0, 6.5), 0.0)
		mud.append(patch)
		lane_side = -lane_side
		ms += _rng.randf_range(55.0, 85.0)
	_start_line()


## The old weir behind the start: broken concrete, blown at GO.
func _build_weir() -> void:
	var weir := Node3D.new()
	weir.name = "OldWeir"
	add_child(weir)
	var xf := track.transform_at(0.0, 0.0, 0.0)
	xf.origin += track.forward_at(0.0) * -70.0
	weir.global_transform = xf
	var concrete := Art.mat(Color("8d8a80"), 0.95)
	for x: float in [-26.0, -15.0, 15.0, 26.0]:
		Art.box(weir, Vector3(10, 16, 6), Vector3(x, 8, 0), concrete)
	for i in 6:
		var chunk := Art.box(weir, Vector3(4, 3, 4), Vector3(_rng.randf_range(-10, 10), 1.5, _rng.randf_range(-6, 6)), concrete)
		chunk.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())


## Holdfast Dam across the end of the road: a concrete wall with a lit sluice
## gate where the road goes in, gauge towers and brass pipes.
func _build_dam() -> void:
	build_holdfast_dam(self, track)


## Holdfast Dam's wall across the end of `track` (shared with the Smelter's Grudge).
static func build_holdfast_dam(parent: Node3D, track: Track) -> void:
	var dam := StaticBody3D.new()
	dam.name = "HoldfastDam"
	parent.add_child(dam)
	dam.global_transform = track.transform_at(track.length, 0.0, 0.0)
	var concrete := Art.mat(Color("9a968c"), 0.95)
	var brass := Art.mat(Art.BRASS, 0.4, 0.7)
	var wall_size := Vector3(Track.WIDTH + 160.0, 42.0, 8.0)
	Art.box(dam, wall_size, Vector3(0, 21, -6), concrete)
	Art.box(dam, Vector3(Track.WIDTH + 4.0, 12.0, 1.0), Vector3(0, 6, -1.6), Art.mat(Art.OIL, 0.6, 0.5))   # the sluice gate
	Art.box(dam, Vector3(Track.WIDTH + 6.0, 1.0, 1.2), Vector3(0, 12.5, -1.4), Art.neon(Color(1.0, 0.75, 0.3), 2.0))
	for x: float in [-30.0, 30.0]:
		Art.box(dam, Vector3(6, 54, 6), Vector3(x, 27, -2), concrete)            # gauge towers
		Art.cylinder(dam, 2.2, 1.0, Vector3(x, 46, 1.2), brass).rotation.x = PI * 0.5
	for x: float in [-60.0, -48.0, 48.0, 60.0]:
		Art.cylinder(dam, 1.4, 40.0, Vector3(x, 20, -1), brass)                  # pipes down the face
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 21, -6)
	dam.add_child(shape)


## A brown-grey wall of water with white foam on top that follows the riverbed.
func _build_flood_wall() -> void:
	_flood_wall = Node3D.new()
	_flood_wall.name = "FloodWall"
	add_child(_flood_wall)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(WATER.r, WATER.g, WATER.b, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var foam := Art.mat(FOAM, 0.8)
	for i in 3:
		# Layers start 8 m behind the front (+Z is behind it), like the storm wall,
		# so the chase camera only goes under when you're caught.
		var h := 12.0 - i * 2.5
		var layer := Art.box(_flood_wall, Vector3(140, h, 2), Vector3(0, h * 0.5, 8.0 + i * 6.0), mat)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flood_layers.append(layer)
		var cap := Art.box(_flood_wall, Vector3(140, 1.2, 2.6), Vector3(0, h + 0.3, 8.0 + i * 6.0), foam)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flood_layers.append(cap)
	var spray := CPUParticles3D.new()
	spray.amount = 70
	spray.lifetime = 1.4
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(30, 2, 2)
	spray.direction = Vector3(0, 1, -1)
	spray.spread = 30.0
	spray.initial_velocity_min = 6.0
	spray.initial_velocity_max = 12.0
	spray.gravity = Vector3(0, -9, 0)
	spray.scale_amount_min = 1.0
	spray.scale_amount_max = 2.5
	var drop := SphereMesh.new()
	drop.radius = 0.6
	drop.height = 1.2
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = foam
	spray.mesh = drop
	spray.position = Vector3(0, 11, 8)
	_flood_wall.add_child(spray)
	_spray = spray
	_flood_wall.global_transform = _flood_transform()


## Where the flood front is; before the start of the track it's extended straight back.
func _flood_transform() -> Transform3D:
	if flood_progress >= 0.0:
		return track.transform_at(flood_progress, 0.0, 0.0)
	var xf := track.transform_at(0.0, 0.0, 0.0)
	xf.origin += track.forward_at(0.0) * flood_progress
	return xf


func _spawn_enemies() -> void:
	# The wrecks were placed before the car existed: give them the car now.
	for o in get_tree().get_nodes_in_group("obstacles"):
		(o as Obstacle).car = car
